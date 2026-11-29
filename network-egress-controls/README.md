# network-egress-controls

Terraform for the design in *Egress Traffic & Internet Security*: workloads with no direct route to the internet, a proxy that only allows named domains, and firewall rules that block restricted countries and known bad addresses.

```
workload (no external IP, tag use-swp)
  -> Cloud NGFW egress policy   deny threat lists + countries, allow what's needed, deny the rest
  -> Secure Web Proxy           next hop mode, allow-listed domains per service account
  -> internet                   through the proxy's own swg-autogen-nat
```

## Layout

```
modules/
  org-policies/       # Step 1: compute.vmExternalIpAccess, run.allowedVPCEgress
  vpc/                # VPC (firewall policy before classic rules), workload + proxy-only subnets,
                      #   optional non-web subnet + NAT, private.googleapis.com DNS
  secure-web-proxy/   # Step 2: gateway (NEXT_HOP_ROUTING_MODE), policy, URL list + rule per app, proxy route
  egress-firewall/    # Step 3: global network firewall policy and rules
  egress-monitoring/  # Step 4: DNS query logging, deny alerts, long-term log bucket, optional SIEM export
envs/
  dev/                # wires it together, plus an optional IAP-only test VM
```

## Firewall rule layout

| Priority | Rule |
| --- | --- |
| 20 | (dev) IAP SSH to the test VM, ingress |
| 100–140 | Deny threat intelligence lists: known malicious IPs, Tor exits, anonymous proxies, crypto miners, VPN providers |
| 200 | Deny restricted countries (`denied_region_codes`, default BY, CN, CU, IR, KP, RU: UK sanctions on Russia and Belarus plus common high-risk jurisdictions). Agree yours with legal and compliance |
| 300 | Allow RFC 1918 |
| 310 | Allow tcp:443 to private.googleapis.com |
| 400 | Allow tcp:80/443 for service accounts with a proxy allow rule. SWP decides |
| 500–9999 | Non-web FQDN/port allows (`fqdn_allows`) |
| 10000 | Deny all egress |

All rules log. The VPC uses `BEFORE_CLASSIC_FIREWALL`, so old classic egress allow rules can't override the policy.

## Logging and retention

Firewall, proxy, DNS, NAT and flow logs are routed to their own log bucket (`egress-logs`) in the env's region, kept for `log_retention_days` (default 365). The `_Default` bucket only keeps 30 days, which is too short for FCA record-keeping or a late-discovered incident.

- `lock_log_bucket = true` makes the retention immutable. This is **irreversible**, so use it in prod once retention is agreed.
- `siem_export = true` also sends the same logs to a Pub/Sub topic (`egress-logs-siem`, stored in-region) for your SIEM to subscribe to.
- Changes to the controls themselves (firewall policy, proxy, org policies) are Admin Activity audit logs, which GCP keeps for 400 days in `_Required`.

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
2. **Enforce, one app at a time.** Add the app to `swp_apps` and give its workloads the `use-swp` tag and its service account. Set `final_deny = true`.
3. **Test from the test VM** (`terraform output test_vm`):
   ```bash
   curl -sI https://api.github.com   # allowed domain: succeeds
   curl -sI https://example.com      # not on the list: refused by the proxy
   ```
   A VM without the `use-swp` tag should reach nothing. Denies should show up in the firewall and proxy logs, and trigger the alerts.
4. **Close the other ways out.** Set `org_policy_parent`, starting with `projects/<dev project>`, then a non-production folder. Then remove the other Cloud NAT gateways on workload subnets, but keep `swg-autogen-nat`.

## Notes and limits

- **Permissions:** the org policies need `roles/orgpolicy.policyAdmin` (usually granted at org level), even for a project parent.
- **DNS:** a network can only have one DNS server policy. If the VPC already has one, turn off `dns_query_logging` and enable logging on the existing policy.
- **Proxy limits:** a next hop proxy serves one region, one per VPC per region, IPv4 only. Unsupported and cross-region traffic is dropped silently.
- **Cloud Run:** Direct VPC egress has no firewall rules logging. Test it separately, using network tags to put revisions on the proxy route.
- **VPN providers list:** `iplist-vpn-providers` blocks commercial VPN endpoints. Check nobody relies on one (for example a vendor's support tooling) before enforcing, or remove it from `threat_intelligence_lists`.
- **Unverified list names:** `iplist-crypto-miners` and `iplist-vpn-providers` haven't been checked against the current Cloud NGFW docs. A wrong name fails at apply, not silently.
- **Occupied Ukraine regions:** Crimea, Donetsk and Luhansk are covered by UK sanctions but aren't ISO countries. Check whether Cloud NGFW supports special codes for them before relying on the country rule.
- **Untested matcher:** the proxy-deny alert matches `jsonPayload.enforcedGatewaySecurityPolicy.matchedRules.action="DENIED"`, the field Google's Secure Web Proxy logging docs describe. It hasn't been checked against real proxy logs, including for requests denied by default because no rule matched. Confirm with a refused request.
- **Not covered:** TLS inspection (path filtering), DNS tunnelling controls, and VPC Service Controls. See the "What This Will Not Stop" table in the article.

Built from the article's commands, which have not been run end to end either. Build it in a non-production project first.
