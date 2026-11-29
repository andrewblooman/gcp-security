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
  egress-monitoring/  # Step 4: DNS query logging, deny alerts
envs/
  dev/                # wires it together, plus an optional IAP-only test VM
```

## Firewall rule layout

| Priority | Rule |
| --- | --- |
| 20 | (dev) IAP SSH to the test VM, ingress |
| 100, 110, 120 | Deny threat intelligence lists: known malicious IPs, Tor exits, anonymous proxies |
| 200 | Deny restricted countries (`denied_region_codes`, default CN, CU, IR, KP, RU). Agree yours with legal and compliance |
| 300 | Allow RFC 1918 |
| 310 | Allow tcp:443 to private.googleapis.com |
| 400 | Allow tcp:80/443 for service accounts with a proxy allow rule. SWP decides |
| 500–9999 | Non-web FQDN/port allows (`fqdn_allows`) |
| 10000 | Deny all egress |

All rules log. The VPC uses `BEFORE_CLASSIC_FIREWALL`, so old classic egress allow rules can't override the policy.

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

1. **Discover.** Apply with `final_deny = false` and no `swp_apps`. Build allow lists from DNS query logs:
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
- **Untested matchers:** the proxy-deny alert matches `resource.type="networkservices.googleapis.com/Gateway"` with `httpRequest.status=403`, which hasn't been checked against real proxy logs. Confirm with a refused request.
- **Not covered:** TLS inspection (path filtering), DNS tunnelling controls, and VPC Service Controls. See the "What This Will Not Stop" table in the article.

Built from the article's commands, which have not been run end to end either. Build it in a non-production project first.
