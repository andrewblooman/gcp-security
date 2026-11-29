# network-egress-controls

Terraform for the design in *Egress Traffic & Internet Security*. Workloads have no direct route to the internet, a proxy allows only named domains, and firewall rules block restricted countries and known bad addresses.

**The assurance goal:** compute can't reach the internet except through the proxy, and only to domains allowed for its service account. This holds even if an attacker with stolen credentials creates a VM. A VM with no tags and no service account gets **no** internet access. Nothing is opt-in: being restricted never depends on a tag or a service account, only getting access does.

```
any VM on the workload subnet (tags and service account don't matter)
  -> Cloud NGFW egress policy   deny threat lists + countries; allow 80/443 only for allow-listed
                                service accounts from the workload subnet; deny everything else
  -> policy-based route         0.0.0.0/0 from the workload subnet -> Secure Web Proxy
  -> Secure Web Proxy           next hop mode, allow-listed domains per service account
  -> internet                   through the proxy's own swg-autogen-nat
```

## Layout

```
modules/
  vpc/                      # VPC (firewall policy before classic rules), workload + proxy-only subnets,
                            #   optional non-web subnet + NAT, private.googleapis.com DNS
  secure-web-proxy/         # Step 2: gateway (NEXT_HOP_ROUTING_MODE), URL list + rule per app,
                            #   policy-based routes forcing the workload subnet through it
  egress-firewall/          # Step 3: global network firewall policy and rules (fails closed)
  folder-egress-guardrail/  # hierarchical firewall policy: no internet from any other VPC in the folder
  egress-monitoring/        # Step 4: DNS query logging, deny alerts, long-term log bucket, optional SIEM export
envs/
  dev/                      # wires it together, plus two IAP-only test VMs
```

## How each layer holds against stolen credentials

| What an attacker tries | What stops it |
| --- | --- |
| Creates a VM with no tags and no service account | Firewall: rule 400 only matches allow-listed service accounts, so the final deny (10000) blocks it |
| Adds an external IP to that VM | Same. Egress rules are evaluated before the source address is translated, so an external IP doesn't help |
| Attaches an app's allow-listed service account, plus an external IP | Policy-based route: all internet traffic from the workload subnet goes to the proxy anyway, which only allows that app's domains |
| Creates a VM in the non-web subnet | Not proxied, but the firewall only allows `fqdn_allows` for specific service accounts. Rule 400 doesn't apply there |
| Uses the default network or creates a new VPC | Folder guardrail (`guardrail_folder_id`): a hierarchical policy denies internet egress from every VPC except the approved one, and can't be overridden from a project |
| Edits the firewall policy or routes | IAM separation (see "What this depends on") |
| Borrows an app's service account to use its allow list | Restrict `iam.serviceAccounts.actAs` (see "What this depends on") |
| Uses Cloud Run or another serverless service instead of a VM | Organisation policy (see "What this depends on") |

## Routing

Policy-based routes, scoped by **source range**, not tags. They're evaluated after special routing paths but before static routes, so whoever creates a VM can't opt out of them.

| Policy-based route | Priority | From | To | Next hop |
| --- | --- | --- | --- | --- |
| bypass | 100 | workload subnet | RFC 1918, `199.36.153.8/30` | normal routing (internal, private.googleapis.com) |
| via proxy | 200 | workload subnet | `0.0.0.0/0` | Secure Web Proxy |

Other subnets aren't affected. The proxy-only subnet (where the proxy's Envoys run) and the non-web subnet keep normal routing. To migrate an existing VPC, move workloads into a proxied subnet, or add their subnet to `proxied_source_ranges`, one subnet at a time.

## Firewall rule layout

The VPC's network firewall policy:

| Priority | Rule |
| --- | --- |
| 20 | (dev) IAP SSH, ingress |
| 100–140 | Deny threat intelligence lists: known malicious IPs, Tor exits, anonymous proxies, crypto miners, VPN providers |
| 200 | Deny restricted countries (`denied_region_codes`, default BY, CN, CU, IR, KP, RU, XC, XD: UK sanctions on Russia, Belarus and occupied Ukraine, plus common high-risk jurisdictions). Agree yours with legal and compliance |
| 300 | Allow RFC 1918 |
| 310 | Allow tcp:443 to private.googleapis.com |
| 400 | Allow tcp:80/443 for service accounts with a proxy allow rule, from the workload subnet only. The proxy decides the domain |
| 500–9999 | Non-web FQDN/port allows (`fqdn_allows`) |
| 10000 | Deny all egress (`final_deny`, **on by default**) |

All rules log. The VPC uses `BEFORE_CLASSIC_FIREWALL`, so old classic egress allow rules can't override the policy.

The folder guardrail (optional, `guardrail_folder_id`) is evaluated before every VPC's own rules:

| Priority | Rule |
| --- | --- |
| 1000 | `goto_next` for internal ranges and private.googleapis.com, every VPC |
| 1100 | `goto_next` for anything from the approved VPC, so its own controls decide |
| 65000 | Deny all other egress |

It cuts off internet egress for **every other VPC in the folder**, so roll it out on a non-production folder first.

## What this depends on

The Terraform covers VMs on the approved VPC, plus other VPCs in the folder once the guardrail is on. Claiming the assurance goal for more than that also depends on controls this project doesn't manage:

- **IAM separation.** Anyone with Editor, or network or security admin rights, on the network project can undo the routes and firewall policy. Keep the network in a Shared VPC host project managed by a separate team. Give workload users only `compute.networkUser` on the workload subnet.
- **Service account use.** Restrict `iam.serviceAccounts.actAs` on allow-listed service accounts to the people and pipelines that deploy those apps. Otherwise stolen credentials can attach one and inherit its allow list.
- **Organisation policies.**
  - `run.allowedVPCEgress` set to `all-traffic`: Cloud Run reaches the internet directly by default, so the VPC controls never see it.
  - `compute.vmExternalIpAccess` as a backstop. The firewall and routes already handle external IPs on the workload subnet.
- **Other services that run code**, such as Cloud Build and Cloud Functions, have their own egress paths. Check each one separately.

Then remove any other Cloud NAT gateways covering workload subnets, keeping the `swg-autogen-nat` gateway that the proxy creates for itself.

## Logging and retention

Firewall, proxy, DNS, NAT and flow logs are routed to their own log bucket (`egress-logs`) in the env's region, kept for `log_retention_days` (default 365). The `_Default` bucket only keeps 30 days, which is too short for FCA record-keeping or a late-discovered incident.

- `lock_log_bucket = true` makes the retention immutable. This is **irreversible**, so use it in prod once retention is agreed.
- `siem_export = true` also sends the same logs to a Pub/Sub topic (`egress-logs-siem`, stored in-region) for your SIEM to subscribe to.
- Changes to the controls themselves (firewall policies, routes, proxy) are Admin Activity audit logs, which GCP keeps for 400 days in `_Required`.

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

1. **Discover.** On a VPC with existing workloads, apply with `final_deny = false` and no `swp_apps` first. Build allow lists from DNS query logs:
   ```
   logName:"dns.googleapis.com%2Fdns_queries"
   ```
   Challenge anything nobody can explain.
2. **Enforce.** Add each app to `swp_apps` with its own service account, then set `final_deny = true` (the default). On an existing VPC, proxy one subnet at a time through `proxied_source_ranges`.
3. **Prove it** (below).
4. **Guardrail.** Set `guardrail_folder_id`, starting with a non-production folder.

## Proving it

The dev env creates two test VMs on the workload subnet (`terraform output test_vms`):
- `egress-test` runs as an allow-listed service account (`test_vm_domains`).
- `egress-test-nosa` has no service account and no tags, like a VM an attacker would create.

Set `test_vm_external_ip = true` to repeat the tests with external IPs. Ideally, run the attacker cases as a test identity that has only the permissions a normal user would have.

| Test | Expected result | Evidence |
| --- | --- | --- |
| `egress-test`: `curl -sI https://api.github.com` | Succeeds | Proxy log, allowed |
| `egress-test`: `curl -sI https://example.com` | Refused by the proxy (403) | Proxy log `DENIED`, proxy alert |
| `egress-test-nosa`: `curl -s -H 'Metadata-Flavor: Google' http://metadata.google.internal/computeMetadata/v1/instance/service-accounts/` | Empty: no service account attached | |
| `egress-test-nosa`: `curl -m 10 -sI https://api.github.com` | **Times out.** Rule 400 doesn't match, so the final deny drops it before it reaches the proxy | Firewall log `deny-all-egress`, firewall alert |
| Both again with `test_vm_external_ip = true` | Same results: an external IP gives no direct path | As above |
| Blocked country (below) | Times out, not refused by the proxy | Firewall log `deny-restricted-countries` |
| As a test user: create a VM in a new VPC in the folder (with the guardrail on) | No internet, or VPC creation refused by IAM | Firewall log from the hierarchical policy |

**Blocked country.** This proves the firewall sees the real destination in next hop mode.
1. Temporarily add a domain hosted in a denied country to `test_vm_domains`, so the proxy would allow it. Check where it resolves first: for example `dig +short yandex.ru`, then look up the IP's country.
2. Apply, then from `egress-test` run `curl -m 10 -sI https://yandex.ru`. It should time out rather than get a proxy refusal.
3. The firewall log should show rule `deny-restricted-countries`, with the destination country in `jsonPayload.remote_location`.
4. Remove the domain afterwards.

## Notes and limits

- **Untested:** routing through policy-based routes rather than a tagged static route hasn't been deployed yet. Check the proxy accepts this traffic, and that VMs with external IPs are routed to the proxy too. Also check that GKE nodes, Dataflow workers and other managed services in proxied subnets still work.
- **One region:** a next hop proxy serves its own region, one per VPC per region, IPv4 only. Unsupported and cross-region traffic is dropped silently. Only put subnets in the proxy's region in `proxied_source_ranges`. A multi-region VPC needs a proxy per region.
- **DNS:** a network can only have one DNS server policy. If the VPC already has one, turn off `dns_query_logging` and enable logging on the existing policy.
- **Cloud Run:** Direct VPC egress has no firewall rules logging, so test it separately.
- **VPN providers list:** `iplist-vpn-providers` blocks commercial VPN endpoints. Check nobody relies on one (for example a vendor's support tooling) before enforcing, or remove it from `threat_intelligence_lists`.
- **Occupied Ukraine regions:** Google's geolocation codes `XC` (Crimea) and `XD` (the so-called Donetsk and Luhansk People's Republics) are in the default list.
- **Proxy deny alert:** it matches `jsonPayload.enforcedGatewaySecurityPolicy.matchedRules.action="DENIED"`, as in Google's Secure Web Proxy logging docs. These show a default denial logged under the `default_denied` rule with that action. Still confirm it with a real refused request.
- **Not covered:**
  - **Data copied to your own bucket.** Every VM can still reach private.googleapis.com, so an attacker could copy data to their own bucket. VPC Service Controls address that.
  - **DNS tunnelling** needs its own control.
  - **TLS inspection** (filtering on paths) isn't set up. See the "What This Will Not Stop" table in the article.

Built from the article's commands, which have not been run end to end either. Build it in a non-production project first.
