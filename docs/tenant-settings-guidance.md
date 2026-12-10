# Fabric tenant settings: rationale and preferred posture

A working reference for the 187 tenant settings exposed by `GET /v1/admin/tenantsettings`, with what
each one does, a preferred default, and the reasoning behind it.

## How to read this

**The preferred column is a starting baseline, not a verdict.** Microsoft's own guidance is explicit
that a security baseline is "a starting point for conversations about your environment, governance
policies, and risk tolerance" rather than a checklist. A setting marked `Off` here is one where the
default posture should be off and enabling it should be a deliberate, documented decision, not one
that's always wrong to enable.

The baseline assumes a **governed enterprise tenant handling non-public data**. A tenant that is
deliberately public-facing, or a sandbox with no real data, will justifiably diverge.

| Preferred | Meaning |
| --- | --- |
| `Off` | Disable by default. Enabling materially widens data egress or trust boundaries. |
| `Off unless needed` | Legitimate uses exist. Enable deliberately, scope to a security group, review periodically. |
| `On` | Enable. Improves posture, or is needed for normal operation with no meaningful downside. |
| `On (scoped)` | Enable, but restrict to a named security group rather than the whole tenant. |
| `Org choice` | Needs information only you have (your own wording, or a setting Microsoft hasn't documented yet). The baseline leaves these commented out. |

For settings with no security or lifecycle reason to change them, the baseline asserts Microsoft's
default rather than leaving them open. That follows two pieces of Microsoft guidance pulling in the
same direction: the Well-Architected Framework says to "disable features that are not required", and
the Fabric adoption roadmap's implementation planning warns that "prohibiting features can lead to user
frustration which can tempt users to create workarounds". So a feature is turned off where it's
legacy, preview, sends data to a third party or widens an identity boundary, and otherwise kept at its
default. Asserting the default still matters, because drift from it then shows up as a diff.

Where a setting supports security-group scoping, `On (scoped)` is almost always better than a blanket
`On`. It's the difference between a capability being available and being available *to everyone*.

Two structural points worth internalising before changing anything:

1. **Default settings favour usability over strict security.** That's Microsoft's own framing. An
   unreviewed tenant is not a secure tenant, it's a convenient one.
2. **Track settings via the admin API and compare against a baseline to detect drift.** This is an
   explicit Well-Architected recommendation, and it's the reason this repo exists: the settings are
   declared in Bicep so drift is a diff rather than a discovery.

## The risk concentration

Not all 187 matter equally. Roughly:

- **Export and sharing (33 settings)** is where data leaves the tenant. Highest concentration of
  genuine exfiltration risk, and the group most worth going through line by line.
- **Advanced networking (5)** and **Admin API / Developer (11)** are small but high-leverage, since they
  govern how the tenant is reached and who can automate against it.
- **Information protection (7)** is the classification layer everything else keys off. If these are
  all off, label-based controls elsewhere have nothing to enforce.
- **Integration (27)** is mostly per-connector SSO toggles, low individual risk, but each one sends
  user identity to a third party, so they should be on only where that connector is actually used.
- The long tail (**preview items, visuals, Q&A, insights, scorecards**) is mostly feature enablement
  where the honest answer is "org choice".

---

## Export and sharing settings

Where data leaves. Worth the most scrutiny of any group.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `PublishToWeb` | Publishes reports to the public internet, no authentication | **Off** | Anonymous public exposure of report data. The single highest-risk setting in Fabric. If ever enabled, audit existing embed codes, because old codes stay live. |
| `AllowExternalDataSharingSwitch` | Share read-only OneLake links outside the org | **Off unless needed** | Recipients can view, build on, and reshare beyond their own tenant. Enable only with a named business case, scoped to a group. |
| `AllowExternalDataSharingReceiverSwitch` | Accept external data shares from other tenants | **Off unless needed** | Inbound counterpart. Brings third-party data (and its licensing/provenance questions) into your tenant. |
| `EnableDatasetInPlaceSharing` | Let users turn on external semantic model sharing | **Off unless needed** | Delegates the external-sharing decision to end users. |
| `ExternalDatasetSharingTenant` | Guests use shared semantic models in *their* tenants | **Off** | Data leaves your tenant's control plane entirely; your labels don't travel with it. |
| `ShareLinkToEntireOrg` | "Anyone in your organization with the link" sharing | **Off** | Explicitly called out in WAF hardening guidance. Defeats least-privilege at the item level. |
| `AllowGuestUserToAccessSharedContent` | Entra guest users can access Fabric | **Off unless needed** | Gate on whether B2B collaboration is genuinely required. |
| `ExternalSharingV2` | Users can invite guests via item sharing | **Off unless needed** | Lets end users expand the Entra directory. Prefer admin-controlled guest onboarding. |
| `ElevatedGuestsTenant` | Guests can browse and request access to content | **Off** | Broadens guest visibility from "what they were given" to "what exists". |
| `AllowGuestLookup` | Guests appear in people-pickers | **Off** | Reduces accidental external sharing. Users can still share by full email if intended. |
| `EmailSubscriptionsToB2BUsers` | Guests can use email subscriptions | **Off** | Recurring automated delivery to external identities. |
| `EmailSubscriptionsToExternalUsers` | Subscriptions to non-directory external addresses | **Off** | Delivery to addresses with no identity governance at all. Depends on `EmailSubscriptionsToB2BUsers`: with that off, external subscriptions are off too and Fabric rejects any update to this one, so the baseline leaves it out. |
| `EmailSubscriptionTenant` | Users can set up email subscriptions | **On** | Default. Attachments and images render in the subscriber's own security context (RLS applies), and delivery outside the directory is governed separately by the two external subscription settings above, both off. |
| `ExportToExcelSetting` | Export visual/report data to Excel | **On (scoped)** | Blanket export blocks tend to get worked around. Prefer sensitivity labels + DLP over a flat ban. |
| `ExportToCsv` | Export to .csv | **On (scoped)** | Note: labels are **not** enforced on .csv/.txt export paths, making this a genuine label-bypass route. |
| `ExportReport` | Download .pbix and paginated reports | **Off unless needed** | Downloads the model *and its data*, not just a rendering. Higher impact than a visual export. |
| `ExportToPowerPoint` / `ExportToWord` / `ExportToImage` / `ExportToMHTML` / `ExportToXML` | Paginated/report export to various formats | **On for PowerPoint/PDF; On (scoped) for the rest** | Microsoft's information protection planning: labels and encryption travel with PowerPoint and PDF exports, while unsupported formats (.xml, .mhtml, .png and Word) "might be disabled". The same article says to restrict only for a regulatory reason and use the activity log otherwise, so the label-less formats are scoped to a group rather than switched off, matching `ExportToCsv`. |
| `Printing` | Print dashboards and reports | **On** | Default. Printing is bounded by what the user can already see, and Microsoft's planning guidance warns that blocking features without a reason pushes users towards workarounds. |
| `ExportVisualImageTenant` | Copy/paste visuals as static images | **On** | Default. Static images only, no underlying data. |
| `AllowNotebookDataExport` | Download data from notebook outputs | **Off unless needed** | Notebook outputs frequently contain raw, unlabelled query results. |
| `LiveConnection` | Analyze in Excel / XMLA live connection | **On (scoped)** | Legitimate and widely used, but it's a full model connection. Scope it. |
| `AllowPowerBIASDQOnTenant` | DirectQuery connections to semantic models | **On** | Default. Microsoft's tenant administration guidance "strongly encourage[s] the use of shared semantic models to encourage data reuse, minimize data silos, and reduce data duplication"; DirectQuery to a semantic model is how composite models reuse them, and the source model's permissions still apply. |
| `CertifyDatasets` | Who can certify content | **On (scoped)** | Certification is a trust signal, so restrict it to data stewards or it becomes noise. |
| `AllowEndorsementMasterDataSwitch` | Who can endorse as master data | **On (scoped)** | Same reasoning as certification. |
| `PromoteContent` | Featured content on Power BI Home | **On** | Default. Featuring content only surfaces items to people who can already open them. |
| `ShareToTeamsTenant` | Teams integration | **On** | Default. Sharing in Teams still requires Power BI permission on the item. Coordinate with the Teams admin, as the planning guidance suggests. |
| `AutoInstallPowerBIAppInTeamsTenant` | Auto-install Power BI Teams app | **On** | Default. Installs the app only; it grants no access to content. |
| `StorytellingTenant` | Power BI add-in for PowerPoint | **On (scoped)** | Microsoft's content creator security planning: "When appropriate, enable this setting for specific groups, such as report creators." A saved deck keeps a snapshot image that can show data the recipient isn't allowed to see, and label protection doesn't apply to the live-embed path. |
| `LoopIntegration` | Share Power BI visuals as Loop components (preview) | **On** | Default. Same live, permission-respecting model as the PowerPoint add-in: RLS/OLS still apply and the component stays in the sharer's OneDrive or SharePoint Embedded, so external reach follows your OneDrive/SharePoint sharing settings. It can't be group-scoped, so lock down Loop external sharing first if that isn't settled. Preview. |

---

## Advanced networking

Small group, disproportionate leverage. These are how the tenant is reached.

The baseline manages the three workspace-level settings and leaves the two tenant-wide ones out. The
workspace-level ones only let workspace admins *add* restrictions to their own workspaces, so turning
them on loosens nothing. Private Link and the public access block change how everyone reaches the
tenant, so they belong in their own sequenced change, not a bulk deploy.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `AllowAccessOverPrivateLinks` | Tenant-level Private Link | **On** *(only after reading the breakage list below)* | WAF: "Use private link instead of public endpoints when possible." But this is **not a transparent network change**. It disables real functionality. See below. |
| `BlockAccessFromPublicNetworks` | Block public internet access | **Off until Private Link is proven** | The end state for a locked-down tenant, but enabling it before Private Link works locks everyone out, including you. Takes ~15 minutes to apply. Sequencing matters. |
| `ConfigureWorkspaceLevelIPFirewallRules` | Workspace admins can set IP firewall rules | **On** | Lets workspace owners tighten beyond the tenant default. Additive control. |
| `WorkspaceBlockInboundAccess` | Workspace-level inbound rules | **On** | Enables per-workspace inbound restriction. Note it supersedes tenant-level private links for configured workspaces. |
| `WorkspaceBlockOutboundAccess` | Workspace outbound access protection | **On** | WAF calls this out directly: block outbound by default, then allow approved destinations. The main control against a notebook exfiltrating to an arbitrary endpoint. |

### What stops working under Private Link

Private Link is the most disruptive setting in this document. It is often presented as a
network-layer control, but in practice **it disables features across the whole platform**, and
several of those conflict directly with recommendations elsewhere in this doc. Microsoft's own
overview opens by telling you to read the entire article before enabling it. That advice is earned.

Two different blast radii apply, and it's important not to conflate them:

- **`AllowAccessOverPrivateLinks` (Private Link on)** already breaks things, on its own.
- **`BlockAccessFromPublicNetworks` (public access blocked)** breaks considerably more, because
  anything that doesn't support private links is then blocked outright rather than quietly falling
  back to the public path.

#### Broken by enabling Private Link alone

| What breaks | Impact |
| --- | --- |
| **On-premises data gateways** | **Not supported. They fail to register.** Private Link must be disabled to run the gateway configurator. Usually the single biggest blocker in an enterprise tenant. VNet data gateways *do* work and are the migration path. |
| **Copilot and AI features** | Not supported under Private Link or closed networks at all. |
| **Purview Information Protection** | Not supported. In Desktop the **Sensitivity button greys out, label info doesn't appear, and .pbix decryption fails.** Mitigable with service tags for EOP/AIP, but it isn't automatic. |
| **Publish to web** | Not supported. No practical loss, since it should be off anyway. |
| **Export to PDF / PowerPoint** | Not supported. |
| **Usage metrics** | Partial data only: Report Open events, no page views or performance data. |
| **Spark starter pools** | Disabled. Jobs move to on-demand custom pools in the workspace's managed VNet, so expect **cold-start latency** on every job. |
| **Capacity Metrics app** | Not supported. |
| **OneLake Catalog Govern tab** | Unavailable. |
| **External images and themes** | Unavailable in reports. |
| **Cross-tenant shortcuts / OneLake data sharing** | Not supported, as Private Link is single-tenant by design. Use OneLake data sharing outside the private path. |
| **Trial capacities** | Don't work over Private Link traffic. |
| **Tenant migration** | Blocked entirely while Private Link is on. |
| **Data Warehouse in pipelines** | Copying data into or out of a Warehouse isn't possible. |
| **Eventstream custom endpoints** | Unsupported as either source or destination. Activator can't ingest from Eventstream. |
| **Data agents** | Kusto, semantic models, and mirrored sources unsupported. No cross-region private-link access for SQL. |
| **Eventhouse** | No OneLake ingestion, no shortcuts to it, no pipeline connection, no queued ingestion, no T-SQL querying. |

#### Additionally broken by blocking public access

| What breaks | Impact |
| --- | --- |
| **Email subscriptions** | Not supported. |
| **Usage metrics** | Goes from partial to **nothing**, because dataset refresh fails outright. |
| **Visual query in Warehouse** | Stops working. |
| **Semantic model / Datamart / Dataflow Gen1 chaining** | Connections fail where one uses another as a source. |
| **Mirrored databases** | Types outside the supported list (open mirroring, Cosmos DB, SQL MI, SAP, SharePoint List, SQL Server 2025) **enter a paused state and can't be started.** |
| **Azure event sources** | Blocked from delivering into Fabric. New configurations blocked; existing ones move to paused. |

#### Operational constraints

- **450 capacities** maximum in a Private Link tenant.
- **Up to 24 hours** before a newly created capacity works, pending private DNS zone propagation.
- **One tenant per private endpoint.** You can't reach multiple Fabric tenants from the same network
  location, only the last one to set up DNS records.
- A set of URLs must stay reachable from client browsers regardless (`login.microsoftonline.com`,
  `graph.microsoft.com`, and for Data Engineering/Data Science, `pypi.org`, `cdn.jsdelivr.net`, and
  others). A genuinely airgapped browser won't work.

#### How this changes the other recommendations

Read these together rather than in isolation:

- **Information protection.** The whole group is recommended `On` above, but Purview IP doesn't work
  under Private Link. Sort out service tags for EOP/AIP *before* enabling, or you'll turn on labels
  and find they've stopped working in Desktop.
- **Copilot.** `EnableAOAI` is moot under Private Link. Decide which capability you want.
- **Audit and usage.** `UsageMetrics` and the Capacity Metrics app degrade or break. Lean on audit
  logs and a SIEM instead, which is where MCSB LT-5 points anyway.
- **Export settings.** PDF/PowerPoint export and email subscriptions stop working. Some of the
  export debate resolves itself.
- **Gateways.** If you depend on on-premises data gateways, migrating to VNet data gateways is a
  prerequisite, not a follow-up.

The honest summary: **Private Link is the right end state for a genuinely sensitive tenant, and a bad
fit for a general-purpose analytics tenant that needs gateways, Copilot, labels in Desktop, and
subscriptions.** Consider [workspace-level private links](https://learn.microsoft.com/en-us/fabric/security/security-workspace-level-private-links-overview)
first, since they confine both the protection and the breakage to the workspaces that need it, rather than
imposing it tenant-wide.

---

## Admin API and Developer settings

Who can automate against the tenant, and how much they see.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `AllowServicePrincipalsUseReadAdminAPIs` | SPs can call read-only admin APIs | **On (scoped)** | Required for automated governance/inventory. Grants read of *all* metadata including user names and emails, so scope tightly to one automation group. |
| `AllowServicePrincipalsUseWriteAdminAPIs` | SPs can call update admin APIs | **On (scoped)** | Needed for declarative tenant management (this repo). Full admin write, the most privileged setting here. One dedicated SP, one group, no humans. The same identity also needs `AllowServicePrincipalsUseReadAdminAPIs`, because listing settings before an update is a read-only admin API call: without it, deploys fail with `InsufficientScopes`. |
| `AdminApisIncludeDetailedMetadata` | Admin APIs return table/column names | **Off unless needed** | Widens what a compromised automation identity can harvest. Enable only if your catalogue needs it. |
| `AdminApisIncludeExpressions` | Admin APIs return DAX and M expressions | **Off unless needed** | Query logic often embeds connection details and business rules. Appears to depend on `AdminApisIncludeDetailedMetadata` (inferred, not yet confirmed), so the baseline leaves it out while that one is off. |
| `ServicePrincipalAccessGlobalAPIs` | SPs can create workspaces, connections, pipelines | **On (scoped)** | Core CI/CD enabler. Scope to deployment identities. |
| `ServicePrincipalAccessPermissionAPIs` | SPs can call Fabric public APIs | **On (scoped)** | As above. |
| `AllowServicePrincipalsCreateAndUseProfiles` | SP profiles for multi-tenant apps | **Off unless needed** | Only relevant to embedded multi-tenancy scenarios. |
| `BlockResourceKeyAuthentication` | Block resource-key auth for streaming datasets | **On** | Kills a shared-secret auth path. Straightforward hardening, and it pushes you towards Entra identities. |
| `Embedding` | Embed content in apps ("for your customers") | **Off unless needed** | Embedded analytics is a deliberate architecture, not a default. |
| `ConfigureFabricIdentityTenantLimit` | Cap on Fabric identities in the tenant | **Off** | Off keeps Microsoft's default cap of 10,000 Fabric identities. With `FabricManagedIdentityTenantSetting` off, nothing needs a higher or lower cap. |
| `FabricManagedIdentityTenantSetting` | Users can create Fabric managed identities (preview) | **Off unless needed** | Every one is a new identity that can be granted access elsewhere. Scope to the people who own identity design, and keep `ConfigureFabricIdentityTenantLimit` as the backstop. |

---

## Information protection

The classification layer. If these are off, label-driven controls elsewhere have nothing to act on.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `EimInformationProtectionEdit` | Users can apply sensitivity labels | **On** | The foundation. WAF: "Enforce the use of sensitivity labels on all content." Requires published Purview sensitivity labels first: without them the update returns `Unauthorized`, which is a missing prerequisite, not a permissions problem. Parent of the four settings below and `BlockProtectedLabelSharingToEntireOrg`. |
| `EimInformationProtectionDataSourceInheritanceSetting` | Inherit labels from data sources | **On** | Classification should follow the data, not depend on a user remembering. |
| `EimInformationProtectionDownstreamInheritanceSetting` | Apply labels to downstream content | **On** | Prevents label laundering, where an unlabelled report is derived from labelled data. |
| `EimInformationProtectionWorkspaceAdminsOverrideAutomaticLabelsSetting` | Workspace admins can override auto-labels | **Off** | Override defeats automatic classification. Enable only with a genuine false-positive problem. |
| `BlockProtectedLabelSharingToEntireOrg` | Block org-wide links on protected content | **On** | Closes the gap between "this is confidential" and "here's a link for everyone". |
| `EimInformationProtectionDefaultLabelDomainSetting` | Domain admins set default domain labels | **Off** | Off by default and in preview. Turn on once domains and their owners are established; until then a domain default label just labels by accident. |
| `DataSecurityForAIInteractions` | Purview secures AI prompts/responses | **On** | On by default and a prerequisite for Purview DSPM for AI, Audit, DLP and eDiscovery over Copilot and data agent prompts (MCSB LT-1 points at DSPM for AI). Enabling the switch costs nothing; the Purview processing is pay-as-you-go only once you turn on the Purview policies. |

> **Important caveat.** Label-based access control is only enforced in the tenant where labels were
> applied, in .pbix files, and in Excel/PowerPoint/PDF via supported export paths. It is **not**
> enforced in cross-tenant scenarios such as external data sharing, or on .csv/.txt export. Labels
> are a strong control with specific, documented holes, so don't treat them as a perimeter.

---

## OneLake settings

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `OneLakeForThirdParty` | External apps (ADLS APIs, Databricks) reach OneLake | **Off unless needed** | Opens OneLake to non-Fabric tooling where Fabric-side controls don't apply. |
| `AllowGetOneLakeUDK` | Issue short-lived user-delegated SAS keys | **Off unless needed** | Max one-hour lifetime and tied to a user identity, so far better than static keys, but still a token-based path out of the platform. |
| `AllowOneLakeUDK` | Authenticate using OneLake SAS tokens | **Off unless needed** | Consumption side of the above. Both are needed for the flow to work. |
| `OneLakeFileExplorer` | OneLake File Explorer sync to Windows | **Off unless needed** | Syncs lake data onto endpoints, moving it into endpoint-DLP territory. |
| `OneLakeDiagnosticLogsEUII` | Include end-user identifiers in diagnostic logs | **On** | Investigations need to know *who*. Weigh against privacy/works-council obligations, because this is a real trade-off rather than a free win. |

---

## Integration settings

Mostly per-connector SSO. Each one forwards user identity (name, email) to a third party, so the rule
is simple: **on only for connectors actually in use**.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `SnowflakeSSO`, `OracleSSO`, `RedshiftSSO`, `DremioSSO`, `GoogleBigQuerySSO`, `DenodoForPowerBISSO`, `StarburstAadSSO` | Per-connector SSO | **Off unless that connector is used** | Each sends user token info externally. SSO itself is good practice (MCSB IM-5), and the risk is leaving unused ones on. |
| `AADSSOForGateway` | Entra SSO for on-premises gateway | **Off unless needed** | Off by default because "a malicious gateway owner" could intercept Entra SSO tokens passing through an on-premises gateway. Microsoft says to restrict who can install gateways before enabling it. Turn on once gateway installers are restricted and a source needs SSO. |
| `AADSSOForVnetGateway` | Entra SSO for VNet gateway | **Off unless needed** | Same reasoning: the gateway is Microsoft-managed but sits in your VNet, so whoever controls the VNet could intercept tokens. Enable once VNet ownership, NSGs and routing are under least privilege. |
| `ASShareableCloudConnectionBindingSecurityModeTenant` | Granular access control for all data connections | **On** | Disconnects shared items when edited by users lacking connection rights. Closes a real privilege-inheritance gap. |
| `AllowNonEntraADAuthInEventStream` | Permit non-Entra (key-based) auth in Eventstream | **Off** | Turning this **off** is what forces Entra-only auth on custom endpoints. The portal wording describes the benefit of disabling it, which reads backwards. Check the actual state, not the sentence. |
| `OnPremAnalyzeInExcel` | XMLA endpoints + Analyze in Excel on-prem models | **Off unless needed** | WAF: "keep XMLA endpoints limited." Full model access. |
| `DatasetExecuteQueries` | Execute Queries REST API (DAX over REST) | **Off unless needed** | Programmatic bulk data extraction path. |
| `PowerBIMCP` | Power BI MCP server endpoint (preview) | **Off unless needed** | New surface exposing artifacts to MCP clients. Preview, so evaluate deliberately. |
| `ODSPRefreshEnforcementTenantAllowAutomaticUpdate` | Auto-update models from OneDrive/SharePoint files | **Off** | File changes can introduce **new data connections** without review. Quiet supply-chain-ish path into a model. |
| `OneDriveSharePointViewerIntegrationTenantSettingV2` / `OneDriveSharePointAllowSharingTenantSetting` | View/share .pbix in OneDrive & SharePoint | **On** | Default, now out of preview. Access is governed by OneDrive and SharePoint permissions, so the control point is your SharePoint sharing policy, not this switch. |
| `VisualizeListInPowerBI` | SharePoint / Microsoft Lists integration | **On** | Default. Builds a report from a list the user can already read. |
| `UseAdbcByDefault` | Apache Arrow (ADBC) connectivity | **Off** | Off by default. A connectivity protocol change with no security benefit; adopt it once you've tested your sources. |
| `ArtifactSearchTenant` | Global search bar | **On** | Default. Search results are permission-trimmed. |
| `ASWritethruContinuousExportTenantSwitch` | Semantic models export to OneLake | **On** | Default. Writes model data into OneLake in the same tenant, which keeps a governed copy rather than an export. |
| `EnableEsriLibraries`, `EsriVisual`, `AzureMaps`, `BingMap` | Mapping visuals/libraries | **On for `AzureMaps`; Off for Esri and Bing** | WAF: "Disable features that are not required." ArcGIS sends location data to Esri, a third party, so it's off unless the licence is in use. Microsoft plans to retire the older Bing map visuals in favour of Azure Maps, so `BingMap` stays off and `AzureMaps` is the supported route; its residency toggles are handled separately below. |
| `AzureMapsCrossRegionDataProcessing`, `AzureMapsThirdPartyDataProcessing` | Map data leaves region / goes to subprocessors | **Off if data residency matters** | These are residency decisions, not feature toggles. |

---

## Copilot, Azure OpenAI, and Azure AI

The controlling question is **data residency**, not whether AI is "safe".

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `EnableAOAI` | Copilot and Azure OpenAI features | **On (scoped)** | Start with a pilot group rather than tenant-wide. Adheres to EU Data Boundary commitments for EU customers. |
| `AllowSendAOAIDataToOtherRegions` | Process AI data outside your geo/compliance boundary | **Off where residency is a requirement** | Only relevant if your capacity sits outside the EU Data Boundary or US. A compliance decision. |
| `AllowStoreAOAIDataInOtherRegions` | *Store* AI data outside your boundary | **Off where residency is a requirement** | Storage is a higher bar than transient processing, so hold this one harder. |
| `AllowUserDataProcessedByAiServicesOutOfGeo` | Same, for Azure AI services | **Off where residency is a requirement** | Consistency with the above. |
| `CopilotCapacitySetupPermissionSwitch` | Designate Copilot capacities | **On** | Default. Lets billing for Copilot be consolidated on one capacity. Capacity admins then see item names tied to user Copilot activity, so keep that role tightly held. |
| `ImmersiveTenantAdminSwitch` | Standalone cross-item Copilot (preview) | **Off unless piloting** | Preview; broadens Copilot's reach across items. |
| `PreppedForCopilotContentDiscovery` | Only approved items in standalone Copilot | **On** | Constrains Copilot to curated, quality-checked items. Cheap guardrail. Appears to depend on `ImmersiveTenantAdminSwitch` (inferred), so it's only deployable once standalone Copilot is piloted; turn both on together. |
| `MicrosoftFoundryTelemetry` | Agent metadata to Microsoft Foundry | **Off unless needed** | Sends metadata to an App Insights resource possibly outside your region/boundary. |
| `AllowA365Observability` | Operations Agent data to Agent 365 (preview) | **Off unless needed** | Same class of cross-boundary processing. |
| `EnableOpenAISubprocessor` | Copilot, AI agents and other AI experiences powered by OpenAI as a Microsoft subprocessor | **Off unless needed** | Off by default. Moves model processing from Azure OpenAI to OpenAI-operated models, which Microsoft lists as outside FedRAMP High, PCI DSS, HITRUST and SOC 1 coverage. If a feature needs it, scope to the same pilot group as `EnableAOAI`. |
| `AllowSendOpenAISubprocessorDataToOtherRegions` | Process OpenAI-subprocessor data outside your geo/compliance boundary | **Off** | Same residency question as `AllowSendAOAIDataToOtherRegions`, for the subprocessor path. |
| `CatalystTenantAdminSwitch` | Users can access Microsoft Copilot in Power BI and Fabric | **Off unless needed** | Off by default and another Copilot entry point. Enable alongside `EnableAOAI` for the same scoped group rather than tenant-wide. |
| `LyraDesktopTenantSwitch` | Power BI Desktop for Apps (preview) | **On (scoped)** | On by default, and it reaches users as soon as IT rolls out the Power BI Desktop update, with no decision taken. It lets report authors build Fabric apps: a database, an API and a hosted front end. Apps in a Pro workspace run on Microsoft-managed capacity within tight limits, so they're a low-risk sandbox. Capacity-backed apps run their database and API calls as *interactive* operations on your capacity, so a few badly built ones can throttle every report sharing it. Scope this to a pilot group until there's a standard for where apps are built, a dedicated capacity for them, and a vCore cap on each app database. |

---

## Workspace settings

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `CreateAppWorkspaces` | Who can create workspaces | **On (scoped)** | WAF: "Restrict workspace creation to admins to prevent sprawl and misconfigurations." Ungoverned sprawl is the root of most Fabric governance debt. |
| `ConfigureFolderRetentionPeriod` | Deleted-workspace retention window | **On (30 days)** | Minimum 7 days regardless; up to 90 configurable. Recovery capability at no security cost. The baseline sets 30 days. |
| `ConfigureArtifactRetentionPeriod` | Fabric item recovery | **On (30 days)** | **Off means item deletion is permanent and immediate.** Microsoft now turns it on with 3 days by default (range 3 to 90); the baseline sets 30 to match workspace retention, giving time to notice a malicious deletion. |
| `RestrictMyFolderCapacity` | Block reassigning My Workspace off Premium | **On** | Keeps personal workspaces on governed capacity. |
| `UseDatasetsAcrossWorkspaces` | Reuse semantic models across workspaces | **On** | Still requires Build permission. Supports a single-source-of-truth model. |

---

## Git integration

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `GitIntegrationTenantSwitch` | Sync workspace items with Git | **On (scoped)** | WAF actively recommends Git-connected workspaces for change tracking and review. A security *positive*. |
| `GitHubTenantSettings` | Allow GitHub as the provider | **Off unless needed** | Off by default. The cross-geo export control isn't enforced for GitHub, and the connector authenticates with a personal access token rather than an Entra identity. Azure DevOps keeps both controls, so prefer it unless your repos live in GitHub. |
| `GitIntegrationSensitivityLabelsTenantSwitch` | Export labelled items to Git | **Off** | Labels don't travel into Git, so this exports classified content into a store with different controls. |
| `GitIntegrationCrossGeoTenantSwitch` | Export to repos in other geographies | **Off where residency matters** | Straightforward data-residency question. |

---

## Additional workloads and template apps

Third-party code and content. Note the standout caveat: **sensitivity labels and encryption are not
applied to items created with additional workloads**, and user data and access tokens are sent to
the workload publisher.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `ThirdPartyPrivateWorkloads` | Workloads not validated by Microsoft | **Off** | Unvalidated third-party code with token access. Only for publishers you actively trust. |
| `FabricAddWorkloadToWorkspace` | Workspace admins add/remove workloads | **Off unless needed** | Pushes a trust decision down to every workspace admin. |
| `FabricAddPartnerWorkload` | Capacity admins add/remove workloads | **Off unless needed** | Same, at capacity scope. |
| `FabricThirdPartyWorkloads` | Workspace admins develop partner workloads | **Off** | Development capability; enable in dev tenants only. |
| `InstallServiceApps` | Install template apps from AppSource | **On** | Default. AppSource template apps have passed Microsoft validation; the unvalidated route stays off. |
| `InstallNonvalidatedTemplateApps` | Install apps *not* in AppSource | **Off** | Unvalidated packages that create workspaces on install. |
| `DevelopServiceApps` / `TemplatePublish` | Publish template apps externally | **Off unless needed** | Outbound distribution of org content. |

---

## Visuals

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `CertifiedCustomVisualsTenant` | Certified visuals only | **On** | Certified visuals can't access external services. The main control against a visual phoning home. |
| `CustomVisualsTenant` | Allow SDK visuals from AppSource/file | **On (scoped)** | Pair with the certified-only setting above. |
| `AllowCVToExportDataToFileTenant` | Custom visuals can download data | **Off** | Explicitly **bypasses your export restrictions**, and the docs say so outright. A hole straight through the export controls. |
| `AllowCVAuthenticationTenant` | AppSource visuals SSO | **Off** | Hands Entra tokens (with names and emails) to third-party visual code, possibly across regions. |
| `AllowCVLocalStorageV2Tenant` | Visuals use browser local storage | **On** | Default. Per-visual, per-user storage capped at 100 KB and cleared after 29 days, used for performance. Not an export path. |
| `WebContentTilesTenant` | Web content tiles on dashboards | **Off** | Microsoft's own description warns it "may expose your org to security risks via malicious web content". |
| `RScriptVisual` | R and Python visuals | **Off unless needed** | Arbitrary script execution in a visual context. |

---

## Audit, usage, and monitoring

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `PlatformMonitoringTenantSetting` | Workspace admins enable monitoring | **On** | Supports MCSB LT-3. Creates a read-only Eventhouse per workspace. |
| `AllowMonitoringDataCollection` | Allow monitoring data collection | **Org choice** | New and not yet documented on Learn. Revisit once Microsoft says what is collected and where it's stored. |
| `MonitoringTenant` | Users can create Monitoring items (preview) | **Off** | Preview item type, so off until evaluated, consistent with the other preview workloads and the planning guidance's staged rollout for new features. |
| `LogAnalyticsAttachForWorkspaceAdmins` | Log Analytics connections | **On (scoped)** | Route to a SIEM. MCSB LT-5 wants centralised log management. |
| `UsageMetrics` | Usage metrics for content creators | **On** | Adoption and stale-content insight. |
| `UsageMetricsTrackUserLevelInfo` | Per-user data in usage metrics | **Off** | Exposes viewers' names and emails to every content creator, not just admins. Data minimisation favours off; Microsoft documents excluding users so they appear as *Unnamed*. Admins keep per-user detail in the activity log. |
| `AllowCapacityMetricsReportUserMask` | Show user data in Capacity Metrics | **On** | Default. Only capacity admins see it, and they need user detail to trace throttling back to a person. |
| `ASCollectQueryTextTelemetryTenantSwitch` | Microsoft stores query text for support | **On** | Default. Query text is stored securely for support use, and Microsoft warns that turning it off "might negatively impact" support. |

---

## Discovery, apps, and everything else

Largely functional. Defaults are reasonable; decide on use case.

| Setting | What it does | Preferred | Why |
| --- | --- | --- | --- |
| `DiscoverDatasetsConsumption` / `DiscoverDatasetsSettingsCertified` / `DiscoverDatasetsSettingsPromoted` | Discoverability of endorsed content | **On** | Metadata-only discovery with request-access. Drives reuse over duplication. |
| `OneLakeCatalogSubItemDiscovery` | Index sub-items (tables, columns, files) in OneLake catalog and global search | **On** | Access-trimmed: per Microsoft's setting text, "users can find objects only if they have access to items that contain them", so no new disclosure boundary, just deeper results within what a user can already open. Improves discovery and cuts shadow copies. Only caveat: table and column *names* become searchable text, so avoid encoding sensitive detail in object names. |
| `AppPush` | Push apps to end users without AppSource | **On** | Default. Pushes an app to people who already have access; it grants nothing new. |
| `PublishContentPack` | Publish apps org-wide | **On (scoped)** | Restrict who can publish to the entire organisation. |
| `M365DataSharing` | Share Fabric data with M365 services | **On** | Default when Fabric and Microsoft 365 share a geography. Results are permission-trimmed and RLS/OLS still apply on open. Keep the cross-geo sub-toggle off, as the baseline does. |
| `WorkspaceCmk` | Customer-managed keys | **Off unless required** | MCSB DP-5: use CMK "if required for regulatory compliance". Real operational burden: lose the key, lose the data. Not free security. |
| `BlockAutoDiscoverAndPackageRefresh` | Block republish / disable package refresh | **Off** | Off by default. Microsoft's guidance prefers shared models that can be republished and refreshed; locking them to the owner adds friction without a security gain. |
| `WebModelingTenantSwitch` | Edit semantic models in the service | **On** | Default. Editing is limited to users with write permission on the model, and it's audited. Teams that want source-controlled models can use Git integration alongside it. |
| `EnableReassignDataDomainSwitch` | Admins override workspace domain assignment | **On** | Administrative flexibility, admin-only. |
| `AllowFreeTrial` | Users can start Fabric trials | **On** | Microsoft's licensing planning: "Generally, don't disable trials. Restricting trials might encourage users to seek workarounds." Disable only with significant cost concerns or a licence approval process. |
| `EmailSecurityGroupsOnOutage` / `InProductOutageNotification` | Outage notifications | **On** | Free operational awareness. The baseline carries a placeholder mail-enabled security group that fails the deploy until you set a monitored one. It must be an existing mail-enabled security group: a user mailbox returns `BadRequest`. |
| `FabricGAWorkloads` | Users can create Fabric items | **On (scoped)** | The master switch for Fabric item creation. |
| Preview item types (`OntologyPreview`, `DigitalOperationsPreview`, `EventDefinitionTenantSwitch`, `MLModelEndpointsTenantSwitch`, `RTHAnomalyDetectionTenantSwitch`) | Enable preview workloads | **Off by default** | Enable individually as evaluated. Preview terms apply, and preview features change without the usual guarantees. |
| `EnableAnonymousDataAccessForFabricApps` | Anonymous data access for Fabric Apps | **Off** | Unauthenticated internet users querying your data. Treat with the same seriousness as Publish to web. |
| `AllowAnonymousAccessForStaticHostedFabricApps` | Allow public-facing Fabric apps (preview) | **Off** | **On by default.** Lets an app's hosted frontend be served to anyone with the URL, without signing in. Same class of decision as Publish to web: enable for a named group if you genuinely publish public apps. |
| `EnforceStrictCspForStaticHostedFabricApps` | Strict content security policy for static-hosted Fabric apps (preview) | **On** | Blocks app frontends from loading or calling anything outside Fabric, Power BI and the app's own backend. Can break deployed apps that use external scripts, fonts or WebAssembly, so test with a small group first. |
| `ForceEmbeddedOnlyForStaticHostedFabricApps` | Force embedded-only hosting for static-hosted Fabric apps (preview) | **Off** | Off by default. Public access and external calls are already blocked by `AllowAnonymousAccessForStaticHostedFabricApps` off and strict CSP on; embedded-only would also stop people opening apps directly. |
| `FabricFeedbackTenantSwitch` / `FabricPromotionTenantSwitch` / `ExpFlightingTenant` | Surveys, conference promos, UX experiments | **On** | Defaults. Cosmetic, with no data-boundary effect. |
| `AzureMapsInFabric` / `AzureMapsWeatherServices` | Azure Maps services and weather data | **On** | Defaults. Location data stays within Azure Maps' processing; the out-of-region and subprocessor toggles that would widen that are off. |
| `AzureMapsInFabricCrossRegionDataProcessing` | Azure Maps data processed outside your boundary | **Off if data residency matters** | Residency decision, same as the Integration-group Azure Maps toggles. |
| `DatamartTenant` | Create Datamarts (preview) | **Off** | Datamarts have been unsupported since 1 November 2025 and are no longer accessible from workspaces. Migrate any remaining ones to a Fabric warehouse. |
| `AdminDataExploreViewPermission` | View-permission users can launch Explore | **On** | Default. Explore runs within the user's existing model permissions, including RLS. |
| `CDSAManagement` | Create and use Gen1 dataflows | **Off** | Microsoft: Dataflow Gen1 is "in a legacy state" and Gen2 is the recommended path for customers with Fabric capacity. Turning this off stops existing Gen1 dataflows being used, so inventory and migrate them first. |
| `TenantSettingPublishGetHelpInfo` | Internal help and support links | **On** | Points users at your own support process, which Microsoft's adoption guidance treats as core to user support. The baseline carries placeholder URLs that fail the deploy until replaced. |
| `AdminCustomDisclaimer` | Custom message before publishing | **Org choice** | Worth turning on, but the value is your own wording (a data-handling reminder at publish time), so there's no sensible default to assert. |
| `AutomatedInsightsTenant` / `AutomatedInsightsEntryPoints` | Automated insights notifications and entry points | **On** | Defaults. Insights are computed over data the user can already see. |
| `RealTimeDashboardEmbeddedApp` | Embedded app visuals in Real-Time Dashboards | **Off unless needed** | Embeds app content into dashboards, the same class of consideration as web content tiles. |
| `AllowOperatorInsightsTenantSwitch` | Insights for operations agents (preview) | **On** | Default. A read-only view over operations agent activity. |
| `ShowActivatorEntryPointsTenantSwitch` | Show "Set alert" button to all Power BI users | **On** | Default. Cosmetic, since only users who can create Fabric items can actually set alerts. |
| `QnaFeedbackLoop` | Owners review questions asked of their data | **On** | Default. Owners see questions asked of their own data. |
| `QnaLsdlSharing` | Share Q&A synonyms org-wide | **On** | Default. Shares synonyms, not data. |
| `QueryScaleOutTenant` | Scale out queries for large semantic models | **On** | Performance; no security impact. |
| `PowerBIGoalsTenant` | Create and use Scorecards | **On** | Default. Feature enablement within existing permissions. |
| `PolicySetTenantSwitch` | Policies (preview) | **Org choice** | New governance preview, not yet documented on Learn. Likely worth enabling for admins once it is. |
| Newer preview item types (`DatabaseAgentTenant`, `ArtifactDeploymentPlanPreview`, `ArtifactIQSharePreview`, `ArtifactConsumerIQSharePreview`) | Database Agent, deployment plans, Share and Share Subscription items | **Off** | Preview workloads, off until evaluated, as for the other preview item types. |
| `DatabaseHubTenant` | Database hub (preview) | **On** | On by default. A navigation hub over databases the user can already access, not a new item type. |
| Plan settings (`AllowUpgradeToPlannerPersona`, `AllowUpgradeToStakeholderPersona`, `EnableOverConsumptionWarning`, `EnableOneLakeStorage`) | Plan item personas, oversubscription warning, Plan storage in OneLake | **Microsoft defaults** (personas and warning on, OneLake storage off) | Licensing and product behaviour for Fabric Plan, with no data-boundary effect. Keep the oversubscription warning on for cost visibility. |

---

## Dependencies and prerequisites

Some settings can only be changed while another one is on. Updating a child while its parent is off
fails with `DependentTenantSettingUpdateBlocked`, even when the update is to switch the child off, and
the error doesn't say which parent is the problem. So a deploy has to apply parents first, and leave a
child alone entirely while its parent is off. With the parent off, Fabric treats the child as off anyway.

`scripts/baseline.json` records these as a `parent` field. The generator emits children with a
`parent` key, `main.bicep` deploys them in a second loop that waits for every other setting, and a child
whose parent the baseline doesn't turn on is emitted commented out.

| Child | Parent | Status |
| --- | --- | --- |
| `EmailSubscriptionsToExternalUsers` | `EmailSubscriptionsToB2BUsers` | Confirmed. Not `EmailSubscriptionTenant`, as you might expect: Microsoft's export and sharing docs say external subscriptions switch off when B2B subscriptions are off. |
| `EimInformationProtectionDataSourceInheritanceSetting` | `EimInformationProtectionEdit` | Confirmed |
| `EimInformationProtectionDownstreamInheritanceSetting` | `EimInformationProtectionEdit` | Confirmed |
| `EimInformationProtectionWorkspaceAdminsOverrideAutomaticLabelsSetting` | `EimInformationProtectionEdit` | Confirmed |
| `EimInformationProtectionDefaultLabelDomainSetting` | `EimInformationProtectionEdit` | Confirmed |
| `BlockProtectedLabelSharingToEntireOrg` | `EimInformationProtectionEdit` | Confirmed |
| `AdminApisIncludeExpressions` | `AdminApisIncludeDetailedMetadata` | Inferred, not yet confirmed |
| `PreppedForCopilotContentDiscovery` | `ImmersiveTenantAdminSwitch` | Inferred, not yet confirmed |

Some settings also need something in place outside Fabric before they'll accept an update:

- **`EimInformationProtectionEdit` needs published Purview sensitivity labels.** Without them the update
  returns `Unauthorized`. Until the labels exist, leave it out of the deploy, and its five children with
  it.
- **`EmailSecurityGroupsOnOutage` needs an existing mail-enabled security group** in `EmailList`. A user
  mailbox returns `BadRequest`.
- **The deploy identity needs both admin API settings**, read as well as write (see below).

---

## Applying this

Practical notes from deploying the baseline end to end.

**Sequence the networking changes.** `BlockAccessFromPublicNetworks` before a working Private Link
locks everyone out, including the admin making the change. Prove the private path first.

**Scope before you enable.** For the ~120 settings supporting security groups, `On (scoped)` is
nearly always better than `On`. The Bicep model in this repo expresses that directly through
`enabledSecurityGroups`.

**Scope to personas, not a group per setting.** One group per on-scoped setting gets unwieldy fast
(18 or more groups, each needing an owner and a membership process). A handful of persona groups, each
standing for a kind of person and mapped to its settings, is easier to run and to explain:

| Persona group | Settings |
| --- | --- |
| `fabric-builders` | `FabricGAWorkloads`, `CreateAppWorkspaces`, `GitIntegrationTenantSwitch`, `LyraDesktopTenantSwitch`, `LogAnalyticsAttachForWorkspaceAdmins` |
| `report-authors` | `CustomVisualsTenant`, `StorytellingTenant` |
| `data-exporters` | `ExportToExcelSetting`, `ExportToCsv`, `ExportToWord`, `ExportToImage`, `ExportToMHTML`, `ExportToXML`, `LiveConnection` |
| `content-stewards` | `CertifyDatasets`, `AllowEndorsementMasterDataSwitch`, `PublishContentPack` |
| `ai-users` | `EnableAOAI` |

The service principal settings stay on their own dedicated groups, never a persona: one for read-only
admin APIs, one for write, one for the public APIs. If workspaces are vended rather than created by
hand, point `CreateAppWorkspaces` at the platform team instead of `fabric-builders`.

Two rules go with this. An on-scoped setting with no group yet stays **off**; it never falls back to
the whole organisation. And narrowing a setting that's on for everyone today to an empty or unfilled
group takes the feature away from everyone, so fill the persona groups *before* the first deploy.

**Treat this as drift detection, not a one-off.** New settings appear regularly. The first capture found
189; a week later 6 were no longer returned, leaving 187. The Well-Architected guidance is to compare live configuration against a
baseline and alert on deviation; `scripts/get-tenant-settings.ps1` plus the checked-in
`deploy/tenant-settings.baseline.bicepparam` is how that works here, with `scripts/baseline.json` holding the posture for each setting so this document's recommendations are machine-readable rather than prose only.
`.github/workflows/check-tenant-settings.yml` runs that comparison weekly and opens a PR when anything moves.

**Bring an existing tenant in without changing it.** A brownfield tenant has months of hand-made
decisions in it. Make the first deploy a no-op: leave out every setting whose posture isn't agreed yet,
and carry each setting's existing groups across (including any automation identities on the admin API
settings) so nothing is narrowed. Once that deploys clean, remove the exclusions in small waves, each
one a reviewable change with a named owner.

**Read the plan for real changes, not the count.** A what-if or plan count overstates what will change,
because property ordering and similar noise show up as differences. For each run, report the settings
that actually change, name the groups being added and removed, and call out anything going from *on for
the whole organisation* today to *specific groups* after, since that's the change that removes access.

**Allow for propagation on the admin API settings.** A change to `AllowServicePrincipalsUseReadAdminAPIs`
or `AllowServicePrincipalsUseWriteAdminAPIs` can take up to about 15 minutes to reach the API. A deploy
that grants its own identity access and immediately uses it will fail in the meantime.

**Give the drift check its own read-only identity.** Detection should not depend on the identity it
is watching. The workflow signs in as a dedicated service principal with no API permissions and no
secret (OIDC federation only), in its own group on `AllowServicePrincipalsUseReadAdminAPIs` and on
nothing else, so it can read every setting but change none. Reusing the extension's deployment
identity would hand full admin write to a scheduled job that only needs to read. Setup is in the
README under *Catching new settings automatically*.

A deploy **replaces** each setting's `enabledSecurityGroups` list rather than adding to it. That matters
most on the two admin API settings, because removing a group there breaks automation rather than a
person's feature. When you deploy `AllowServicePrincipalsUseReadAdminAPIs`, list the drift check's group,
the deploy identity's group, and any existing automation's groups (inventory, scanners, monitoring)
alongside each other, or the deploy silently removes their access. In a brownfield tenant, check who is
on both settings today before the first deploy. For the drift check, the next weekly run fails on
authorisation. That
failure is loud by design (the workflow treats any exit other than clean or drift as an error), but
it is easier to avoid than to diagnose.

## Sources

- [Tenant settings index, Microsoft Fabric](https://learn.microsoft.com/en-us/fabric/admin/tenant-settings-index), the authoritative per-setting reference
- [Security considerations for Microsoft Fabric workloads, Azure Well-Architected Framework](https://learn.microsoft.com/en-us/azure/well-architected/microsoft-fabric/security)
- [Azure security baseline for Microsoft Fabric](https://learn.microsoft.com/en-us/security/benchmark/azure/baselines/fabric-security-baseline) (MCSB v1.0)
- [Microsoft Fabric security fundamentals](https://learn.microsoft.com/en-us/fabric/security/security-fundamentals)
- [Microsoft Fabric end-to-end security scenario](https://learn.microsoft.com/en-us/fabric/security/security-scenario)
- [Power BI implementation planning: Tenant administration](https://learn.microsoft.com/en-us/power-bi/guidance/powerbi-implementation-planning-tenant-administration), the Fabric adoption roadmap's guidance on deciding, documenting and reviewing tenant settings
- [Power BI implementation planning: Information protection](https://learn.microsoft.com/en-us/power-bi/guidance/powerbi-implementation-planning-info-protection), for which export formats carry sensitivity labels
- [Power BI implementation planning: Content creator security planning](https://learn.microsoft.com/en-us/power-bi/guidance/powerbi-implementation-planning-security-content-creator-planning)
- [Power BI implementation planning: Subscriptions, licenses, and trials](https://learn.microsoft.com/en-us/power-bi/guidance/powerbi-implementation-planning-subscriptions-licenses-trials)
- [Microsoft Entra SSO for gateways](https://learn.microsoft.com/en-us/power-bi/connect-data/service-gateway-azure-active-directory-sso) and [Retention and recovery in Fabric](https://learn.microsoft.com/en-us/fabric/admin/retention-recovery)
