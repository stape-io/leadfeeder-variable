# Leadfeeder IP-Enrich Variable for Google Tag Manager Server Side 


Leadfeeder IP-Enrich API allows you to uncover company information related to an IPv4 or IPv6 address.

## Configuration

- **API**: *Leadfeeder API v1* (`api.leadfeeder.com/v1/ip/enrich`, default for new variables) or *Legacy IP-Enrich API* (`api.lf-discover.com`, existing keys only).
- **API Key**: Leadfeeder → Settings → Personal → API Keys (requires an IP Enrich subscription).
- **Account ID** (API v1 only, required): returned by `GET https://api.leadfeeder.com/v1/accounts`.
- **IP address**: optional; falls back to `ip_override` from event data, then to the IP of the incoming request.
- **Output format** (API v1): *Simplified* flat object (`company_name`, `company_domain`, `company_type`, …) or *Raw* JSON:API response.
- **Return a single field**: field name must match the output format – `company_name` for Simplified, `data.relationships.company.attributes.name` for Raw, `company.domain` for Legacy.

## Useful link:
- https://stape.io/blog/leadfeeder-ip-enrich-variable-for-server-google-tag-manager
## Open Source

Leadfeeder IP-Enrich Variable for GTM Server Side is developed and maintained by [Stape Team](https://stape.io/) under the Apache 2.0 license.

### GTM Gallery Status
🟢 [Listed](https://tagmanager.google.com/gallery/#/owners/stape-io/templates/leadfeeder-variable)
