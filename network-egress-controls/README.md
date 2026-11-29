# network-egress-controls

Terraform for the design in *Egress Traffic & Internet Security*: workloads with no direct route to the internet, a proxy that only allows named domains, and firewall rules that block restricted countries and known bad addresses.

```
workload (no external IP; every VM's default route goes to the proxy)
  -> Cloud NGFW egress policy   deny threat lists + countries, allow what's needed, deny the rest
  -> Secure Web Proxy           next hop mode, allow-listed domains per service account
  -> internet                   through the proxy's own swg-autogen-nat
```

## Layout

```
modules/
  vpc/                # VPC (firewall policy before classic rules), workload + proxy-only subnets,
                      #   optional non-web subnet + NAT, private.googleapis.com DNS
  secure-web-proxy/   # Step 2: gateway (NEXT_HOP_ROUTING_MODE), policy, URL list + rule per app, proxy route
  egress-firewall/    # Step 3: global network firewall policy and rules
  egress-monitoring/  # Step 4: DNS query logging, deny alerts, long-term log bucket, optional SIEM export
envs/
  dev/                # wires it together, plus an optional IAP-only test VM
```

## Routing

| Route | Priority | Applies to | Next hop |
| --- | --- | --- | --- |
| `199.36.153.8/30` | 1000 | every VM | internet gateway (private.googleapis.com; more specific, so it always wins) |
| `0.0.0.0/0` non-web bypass | 800 | VMs tagged `nonweb-egress` | internet gateway, via the non-web subnet's NAT |
| `0.0.0.0/0` via proxy | 900 | **every VM** (`swp_route_tag = null`) | Secure Web Proxy |
| `0.0.0.0/0` default | 1000 | every VM | internet gateway (never used for 0/0: the proxy route is preferred) |

Internet access always goes through the proxy unless a workload is explicitly tagged out. A tag is only an exception, and it isn't a bypass. A `nonweb-egress` VM on the workload subnet reaches nothing, because there's no NAT and no external IP. On the non-web subnet, the firewall only allows its FQDN and port rules. Routes can't be scoped to a subnet, only to tags. That's why the exception is a tag.

## Firewall rule layout

| Priority | Rule |
| --- | --- |
| 20 | (dev) IAP SSH to the test VM, ingress |
| 100–140 | Deny threat intelligence lists: known malicious IPs, Tor exits, anonymous proxies, crypto miners, VPN providers |
| 200 | Deny restricted countries (`denied_region_codes`, default BY, CN, CU, IR, KP, RU, XC, XD: UK sanctions on Russia, Belarus and occupied Ukraine, plus common high-risk jurisdictions). Agree yours with legal and compliance |
| 300 | Allow RFC 1918 |
| 310 | Allow tcp:443 to private.googleapis.com |
| 400 | Allow tcp:80/443 for service accounts with a proxy allow rule, from the workload subnet only. SWP decides |
| 500–9999 | Non-web FQDN/port allows (`fqdn_allows`) |
| 10000 | Deny all egress |

All rules log. The VPC uses `BEFORE_CLASSIC_FIREWALL`, so old classic egress allow rules can't override the policy.

## Logging and retention

Firewall, proxy, DNS, NAT and flow logs are routed to their own log bucket (`egress-logs`) in the env's region, kept for `log_retention_days` (default 365). The `_Default` bucket only keeps 30 days, which is too short for FCA record-keeping or a late-discovered incident.

- `lock_log_bucket = true` makes the retention immutable. This is **irreversible**, so use it in prod once retention is agreed.
- `siem_export = true` also sends the same logs to a Pub/Sub topic (`egress-logs-siem`, stored in-region) for your SIEM to subscribe to.
- Changes to the controls themselves (firewall policy, proxy) are Admin Activity audit logs, which GCP keeps for 400 days in `_Required`.

## Before you start: close the other ways out

The proxy only helps if workloads can't go around it, and that is enforced outside this project, with organisation policies you manage centrally:

- `compute.vmExternalIpAccess`: no external IPs. Rule 400 can't tell a VM with an external IP from one on the proxy route, so on the workload subnet an external IP is a direct path out on 80/443.
- `run.allowedVPCEgress` set to `all-traffic`: Cloud Run revisions send all traffic through the VPC.

Then remove any other Cloud NAT gateways covering workload subnets, keeping the `swg-autogen-nat` gateway that the proxy creates for itself.

## Deploy

```bash
cd envs/dev
cp backend.hcl.example backend.hcl
cp terraform.tfvars.example terraform.tfvars
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan && terraform apply tfplan
```

**Cost:** one Secure Web Proxy gateway is about $912/month before traffic ($1.25/hour + $0.018/GB). `terraform destroy` the dev env when you're not using it.

### Roll out safely

1. **Discover.** Apply with `final_deny = false` (the module default; dev turns it on because it builds an empty VPC) and no `swp_apps`. Build allow lists from DNS query logs:
   ```
   logName:"dns.googleapis.com%2Fdns_queries"
   ```
   Challenge anything nobody can explain.
2. **Enforce, one app at a time.** Add the app to `swp_apps` and give its workloads its service account.
   - **New VPC:** leave `swp_route_tag = null`, so every VM uses the proxy from the start.
   - **VPC with existing workloads:** routing everything at once would cut off apps that aren't on an allow list yet. Set `swp_route_tag = "use-swp"`, tag each app's workloads as you move it, then set it back to `null` once all apps are moved.
   - Set `final_deny = true`.
3. **Test from the test VM** (`terraform output test_vm`):
   ```bash
   curl -sI https://api.github.com   # allowed domain: succeeds
   curl -sI https://example.com      # not on the list: refused by the proxy
   ```
   - A VM whose service account has no proxy allow rule should be refused by the proxy.
   - With a non-web subnet: a VM tagged `nonweb-egress` on the **workload** subnet should reach nothing.
   - **Blocked country.** This proves the firewall sees the real destination in next hop mode. Temporarily add a domain hosted in a denied country to `test_vm_domains`, so the proxy would allow it. Check where it resolves first (for example `dig +short yandex.ru`, then look up the IP's country), and apply. `curl -m 10 -sI https://yandex.ru` should time out rather than get a proxy refusal. The firewall log should show rule `deny-restricted-countries`, with the destination country in `jsonPayload.remote_location`. Remove the domain afterwards.
   - Denies should show up in the firewall and proxy logs, and trigger the alerts.

## Notes and limits

- **DNS:** a network can only have one DNS server policy. If the VPC already has one, turn off `dns_query_logging` and enable logging on the existing policy.
- **Proxy limits:** a next hop proxy serves one region, one per VPC per region, IPv4 only. Unsupported and cross-region traffic is dropped silently.
- **Cloud Run:** Direct VPC egress has no firewall rules logging. Test it separately. With the untagged proxy route, revisions using all-traffic VPC egress go through the proxy without extra tags.
- **Untagged route, untested:** routing every VM through the proxy follows from the tagged design, but hasn't been tested. Check that GKE nodes, Dataflow workers and other managed services on the VPC still work, and that the proxy's own egress through `swg-autogen-nat` is unaffected.
- **One region:** an untagged route applies to every VM in the VPC, but a next hop proxy only serves its own region. Cross-region traffic is dropped silently. In a multi-region VPC, add a proxy per region and scope each route with a tag.
- **VPN providers list:** `iplist-vpn-providers` blocks commercial VPN endpoints. Check nobody relies on one (for example a vendor's support tooling) before enforcing, or remove it from `threat_intelligence_lists`.
- **Occupied Ukraine regions:** Google's geolocation codes `XC` (Crimea) and `XD` (the so-called Donetsk and Luhansk People's Republics) are in the default list.
- **Proxy deny alert:** it matches `jsonPayload.enforcedGatewaySecurityPolicy.matchedRules.action="DENIED"`, as in Google's Secure Web Proxy logging docs. These show a default denial logged under the `default_denied` rule with that action. Still confirm it with a real refused request.
- **Not covered:** TLS inspection (path filtering), DNS tunnelling controls, and VPC Service Controls. See the "What This Will Not Stop" table in the article.

Built from the article's commands, which have not been run end to end either. Build it in a non-production project first.
