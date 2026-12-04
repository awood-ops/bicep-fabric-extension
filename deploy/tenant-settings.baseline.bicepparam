// Recommended starting baseline for Fabric tenant settings, aligned to
// docs/tenant-settings-guidance.md. Regenerate with scripts/regenerate-baseline.ps1.
//
// This asserts a posture rather than capturing one. Read before deploying:
//
//   - Entries marked DECIDE are commented out. They have no security-driven answer, so the baseline
//     takes no position and they do nothing on deploy. The current tenant value is shown as a
//     starting point. Uncomment the ones you want to own.
//   - Settings with enabledSecurityGroups carry <placeholder> values on purpose. Fill them in or
//     the deploy fails, which is preferable to silently enabling something tenant-wide.
//   - The five Advanced networking settings are deliberately absent. Private Link is the most
//     disruptive change in Fabric and needs its own sequenced rollout, not a line in a bulk apply.
//     See "What stops working under Private Link" in the guidance.
//   - Postures are a defensible default for a governed tenant holding non-public data, not a
//     verdict. Review against your own risk tolerance before applying.
using 'main.bicep'
param tenantSettings = [
  // Microsoft Entra single sign-on for on-premises data gateway
  {
    name: 'AADSSOForGateway'
    enabled: false
  }
  // Microsoft Entra single sign-on for virtual network (VNet) data gateway
  {
    name: 'AADSSOForVnetGateway'
    enabled: false
  }
  // Enhance admin APIs responses with detailed metadata
  {
    name: 'AdminApisIncludeDetailedMetadata'
    enabled: false
  }
  // Enhance admin APIs responses with DAX and mashup expressions
  {
    name: 'AdminApisIncludeExpressions'
    enabled: false
  }
  // Show a custom message before publishing reports
  // DECIDE - no default recommended. Currently: false
  // {
  //   name: 'AdminCustomDisclaimer'
  //   enabled: false
  //   properties: [
  //     {
  //       name: 'AdminCustomDisclaimer'
  //       value: ''
  //       type: 'Freetext'
  //     }
  //   ]
  // }
  // Users with view permission can launch Explore
  {
    name: 'AdminDataExploreViewPermission'
    enabled: true
  }
  // Enable sending Operations Agents observability data to Agent 365 (preview)
  {
    name: 'AllowA365Observability'
    enabled: false
    delegateToCapacity: true
  }
  // Allow public-facing Fabric apps (preview)
  {
    name: 'AllowAnonymousAccessForStaticHostedFabricApps'
    enabled: false
  }
  // Show user data in the Fabric Capacity Metrics app and reports
  {
    name: 'AllowCapacityMetricsReportUserMask'
    enabled: true
  }
  // AppSource Custom Visuals SSO
  {
    name: 'AllowCVAuthenticationTenant'
    enabled: false
  }
  // Allow access to the browser's local storage
  {
    name: 'AllowCVLocalStorageV2Tenant'
    enabled: true
  }
  // Allow downloads from custom visuals
  {
    name: 'AllowCVToExportDataToFileTenant'
    enabled: false
  }
  // Endorse master data
  {
    name: 'AllowEndorsementMasterDataSwitch'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Users can accept external data shares
  {
    name: 'AllowExternalDataSharingReceiverSwitch'
    enabled: false
  }
  // External data sharing
  {
    name: 'AllowExternalDataSharingSwitch'
    enabled: false
  }
  // Users can try Microsoft Fabric paid features
  {
    name: 'AllowFreeTrial'
    enabled: true
  }
  // Use short-lived user-delegated SAS tokens
  {
    name: 'AllowGetOneLakeUDK'
    enabled: false
  }
  // Users can see guest users in lists of suggested people
  {
    name: 'AllowGuestLookup'
    enabled: false
  }
  // Guest users can access Microsoft Fabric
  {
    name: 'AllowGuestUserToAccessSharedContent'
    enabled: false
  }
  // Allow monitoring data collection
  // DECIDE - no default recommended. Currently: false
  // {
  //   name: 'AllowMonitoringDataCollection'
  //   enabled: false
  //   delegateToCapacity: false
  // }
  // Allow non-Entra ID auth in Eventstream
  {
    name: 'AllowNonEntraADAuthInEventStream'
    enabled: false
  }
  // Users with read or write permission can download data from notebooks
  {
    name: 'AllowNotebookDataExport'
    enabled: false
  }
  // Authenticate with OneLake user-delegated SAS tokens
  {
    name: 'AllowOneLakeUDK'
    enabled: false
    delegateToWorkspace: true
  }
  // Insights for operations agents (preview)
  {
    name: 'AllowOperatorInsightsTenantSwitch'
    enabled: true
    delegateToCapacity: true
  }
  // Allow DirectQuery connections to Power BI semantic models
  {
    name: 'AllowPowerBIASDQOnTenant'
    enabled: true
  }
  // Data sent to Azure OpenAI can be processed outside your capacity's geographic region, compliance boundary, or national cloud instance
  {
    name: 'AllowSendAOAIDataToOtherRegions'
    enabled: false
    delegateToCapacity: false
  }
  // Data sent to OpenAI as a Microsoft Subprocessor can be processed outside your capacity's geographic region, compliance boundary, or national cloud instance
  {
    name: 'AllowSendOpenAISubprocessorDataToOtherRegions'
    enabled: false
    delegateToCapacity: false
  }
  // Allow service principals to create and use profiles
  {
    name: 'AllowServicePrincipalsCreateAndUseProfiles'
    enabled: false
  }
  // Service principals can access read-only admin APIs
  {
    name: 'AllowServicePrincipalsUseReadAdminAPIs'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Service principals can access admin APIs used for updates
  {
    name: 'AllowServicePrincipalsUseWriteAdminAPIs'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Data sent to Azure OpenAI can be stored outside your capacity's geographic region, compliance boundary, or national cloud instance
  {
    name: 'AllowStoreAOAIDataInOtherRegions'
    enabled: false
  }
  // Users can upgrade to a Planner persona
  {
    name: 'AllowUpgradeToPlannerPersona'
    enabled: true
    delegateToCapacity: true
  }
  // Users can upgrade to a Stakeholder persona
  {
    name: 'AllowUpgradeToStakeholderPersona'
    enabled: true
    delegateToCapacity: true
  }
  // Allow data processing outside geographic region for Azure AI services
  {
    name: 'AllowUserDataProcessedByAiServicesOutOfGeo'
    enabled: false
    delegateToCapacity: false
  }
  // Push apps to end users
  {
    name: 'AppPush'
    enabled: true
  }
  // Enable Share Subscription Item (preview)
  {
    name: 'ArtifactConsumerIQSharePreview'
    enabled: false
    delegateToCapacity: true
  }
  // Users can create dbt job items (preview)
  {
    name: 'ArtifactDBTItemTenantSwitch'
    enabled: false
    delegateToCapacity: false
  }
  // Users can create deployment plan (preview) items
  {
    name: 'ArtifactDeploymentPlanPreview'
    enabled: false
    delegateToCapacity: true
  }
  // Enable Share Item (preview)
  {
    name: 'ArtifactIQSharePreview'
    enabled: false
    delegateToCapacity: true
  }
  // Use global search for Power BI
  {
    name: 'ArtifactSearchTenant'
    enabled: true
  }
  // Microsoft can store query text to aid in support investigations
  {
    name: 'ASCollectQueryTextTelemetryTenantSwitch'
    enabled: true
  }
  // Enable granular access control for all data connections
  {
    name: 'ASShareableCloudConnectionBindingSecurityModeTenant'
    enabled: true
  }
  // Semantic models can export data to OneLake
  {
    name: 'ASWritethruContinuousExportTenantSwitch'
    enabled: true
  }
  // Install Power BI app for Microsoft Teams automatically
  {
    name: 'AutoInstallPowerBIAppInTeamsTenant'
    enabled: true
  }
  // Show entry points for insights (preview)
  {
    name: 'AutomatedInsightsEntryPoints'
    enabled: true
  }
  // Receive notifications for top insights (preview)
  {
    name: 'AutomatedInsightsTenant'
    enabled: true
  }
  // Users can use the Azure Maps visual
  {
    name: 'AzureMaps'
    enabled: true
  }
  // Data sent to Azure Maps can be processed outside your tenant's geographic region, compliance boundary, or national cloud instance
  {
    name: 'AzureMapsCrossRegionDataProcessing'
    enabled: false
  }
  // Users can use Azure Maps services
  {
    name: 'AzureMapsInFabric'
    enabled: true
  }
  // Data sent to Azure Maps can be processed outside your capacity's geographic region, compliance boundary or national cloud instance
  {
    name: 'AzureMapsInFabricCrossRegionDataProcessing'
    enabled: false
  }
  // Data sent to Azure Maps can be processed by Microsoft Online Services Subprocessors 
  {
    name: 'AzureMapsThirdPartyDataProcessing'
    enabled: false
  }
  // Users can use Azure Maps Weather Services (Preview)
  {
    name: 'AzureMapsWeatherServices'
    enabled: true
  }
  // Map and filled map visuals
  {
    name: 'BingMap'
    enabled: false
  }
  // Block republish and disable package refresh
  {
    name: 'BlockAutoDiscoverAndPackageRefresh'
    enabled: false
  }
  // Restrict content with protected labels from being shared via link with everyone in your organization
  {
    name: 'BlockProtectedLabelSharingToEntireOrg'
    enabled: true
  }
  // Block ResourceKey Authentication
  {
    name: 'BlockResourceKeyAuthentication'
    enabled: true
  }
  // Users can access Microsoft Copilot in Power BI and Microsoft Fabric
  {
    name: 'CatalystTenantAdminSwitch'
    enabled: false
  }
  // Create and use Gen1 dataflows
  {
    name: 'CDSAManagement'
    enabled: false
  }
  // Add and use certified visuals only (block uncertified)
  {
    name: 'CertifiedCustomVisualsTenant'
    enabled: true
  }
  // Certification
  {
    name: 'CertifyDatasets'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToDomain: false
    properties: [
      {
        name: 'CertificationDocumentationUrl'
        value: ''
        type: 'Url'
      }
    ]
  }
  // Allow cross-tenant customer-managed keys
  {
    name: 'CMKForWorkspace_CrossTenantValidationBypass'
    enabled: false
  }
  // Fabric item recovery
  {
    name: 'ConfigureArtifactRetentionPeriod'
    enabled: true
    properties: [
      {
        name: 'ArtifactRetentionPeriod'
        value: '30'
        type: 'Integer'
      }
    ]
  }
  // Define maximum number of Fabric identities in a tenant
  {
    name: 'ConfigureFabricIdentityTenantLimit'
    enabled: false
    properties: [
      {
        name: 'FabricIdentityTenantLimit'
        value: ''
        type: 'Integer'
      }
    ]
  }
  // Define workspace retention period
  {
    name: 'ConfigureFolderRetentionPeriod'
    enabled: true
    properties: [
      {
        name: 'FolderRetentionPeriod'
        value: '30'
        type: 'Integer'
      }
    ]
  }
  // Capacities can be designated as Fabric Copilot capacities
  {
    name: 'CopilotCapacitySetupPermissionSwitch'
    enabled: true
  }
  // Create workspaces
  {
    name: 'CreateAppWorkspaces'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Allow visuals created using the Power BI SDK
  {
    name: 'CustomVisualsTenant'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Users can set up Database Agent (preview)
  {
    name: 'DatabaseAgentTenant'
    enabled: false
  }
  // Users can access the Database hub (preview)
  {
    name: 'DatabaseHubTenant'
    enabled: true
    delegateToCapacity: true
  }
  // Create Datamarts (preview)
  {
    name: 'DatamartTenant'
    enabled: false
  }
  // Allow Microsoft Purview to secure AI interactions
  {
    name: 'DataSecurityForAIInteractions'
    enabled: true
  }
  // Semantic Model Execute Queries REST API
  {
    name: 'DatasetExecuteQueries'
    enabled: false
  }
  // Enable Denodo SSO
  {
    name: 'DenodoForPowerBISSO'
    enabled: false
  }
  // Publish template apps
  {
    name: 'DevelopServiceApps'
    enabled: false
  }
  // Users can create Digital Twin Builder (preview) items
  {
    name: 'DigitalOperationsPreview'
    enabled: false
    delegateToCapacity: true
  }
  // Discover content
  {
    name: 'DiscoverDatasetsConsumption'
    enabled: true
  }
  // Make certified content discoverable 
  {
    name: 'DiscoverDatasetsSettingsCertified'
    enabled: true
  }
  // Make promoted content discoverable
  {
    name: 'DiscoverDatasetsSettingsPromoted'
    enabled: true
  }
  // Dremio SSO
  {
    name: 'DremioSSO'
    enabled: false
  }
  // Apply sensitivity labels from data sources to their data in Power BI
  {
    name: 'EimInformationProtectionDataSourceInheritanceSetting'
    enabled: true
  }
  // Domain admins can set default sensitivity labels for their domains (preview)
  {
    name: 'EimInformationProtectionDefaultLabelDomainSetting'
    enabled: false
  }
  // Automatically apply sensitivity labels to downstream content
  {
    name: 'EimInformationProtectionDownstreamInheritanceSetting'
    enabled: true
  }
  // Allow users to apply sensitivity labels for content
  {
    name: 'EimInformationProtectionEdit'
    enabled: true
  }
  // Allow workspace admins to override automatically applied sensitivity labels
  {
    name: 'EimInformationProtectionWorkspaceAdminsOverrideAutomaticLabelsSetting'
    enabled: false
  }
  // Guest users can browse and access Fabric content
  {
    name: 'ElevatedGuestsTenant'
    enabled: false
  }
  // Receive email and Teams notifications for service outages or incidents
  {
    name: 'EmailSecurityGroupsOnOutage'
    enabled: true
    properties: [
      {
        name: 'EmailList'
        value: '<mail-enabled-security-group@your-domain>'
        type: 'MailEnabledSecurityGroup'
      }
    ]
  }
  // B2B guest users can set up and be subscribed to email subscriptions
  {
    name: 'EmailSubscriptionsToB2BUsers'
    enabled: false
  }
  // Users can send email subscriptions to external users
  {
    name: 'EmailSubscriptionsToExternalUsers'
    enabled: false
  }
  // Users can set up email subscriptions
  {
    name: 'EmailSubscriptionTenant'
    enabled: true
  }
  // Embed content in apps
  {
    name: 'Embedding'
    enabled: false
  }
  // Enable anonymous data access for Fabric Apps (Preview)
  {
    name: 'EnableAnonymousDataAccessForFabricApps'
    enabled: false
  }
  // Users can use Copilot, AI Agents and other AI experiences powered by Azure OpenAI
  {
    name: 'EnableAOAI'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToCapacity: true
  }
  // Allow specific users to turn on external data sharing
  {
    name: 'EnableDatasetInPlaceSharing'
    enabled: false
  }
  // ArcGIS GeoAnalytics for Fabric Runtime
  {
    name: 'EnableEsriLibraries'
    enabled: false
    delegateToCapacity: true
  }
  // Store new Plan items in OneLake
  {
    name: 'EnableOneLakeStorage'
    enabled: false
    delegateToWorkspace: true
    delegateToCapacity: true
  }
  // Users can use Copilot, AI Agents and other AI experiences powered by OpenAI as a Microsoft Subprocessor
  {
    name: 'EnableOpenAISubprocessor'
    enabled: false
    delegateToCapacity: false
  }
  // Show Oversubscription Warning
  {
    name: 'EnableOverConsumptionWarning'
    enabled: true
    delegateToCapacity: true
  }
  // Allow tenant and domain admins to override workspace assignments (preview)
  {
    name: 'EnableReassignDataDomainSwitch'
    enabled: true
  }
  // Enforce a strict content security policy for static-hosted Fabric Apps (preview)
  {
    name: 'EnforceStrictCspForStaticHostedFabricApps'
    enabled: true
  }
  // Use ArcGIS Maps for Power BI
  {
    name: 'EsriVisual'
    enabled: false
  }
  // Enable Event Schema Sets in Real-Time Hub (preview)
  {
    name: 'EventDefinitionTenantSwitch'
    enabled: false
    delegateToCapacity: false
  }
  // Help Power BI optimize your experience
  {
    name: 'ExpFlightingTenant'
    enabled: true
  }
  // Download reports
  {
    name: 'ExportReport'
    enabled: false
  }
  // Export to .csv
  {
    name: 'ExportToCsv'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Export to Excel
  {
    name: 'ExportToExcelSetting'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Export reports as image files
  {
    name: 'ExportToImage'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToWorkspace: false
    delegateToDomain: false
  }
  // Export reports as MHTML documents
  {
    name: 'ExportToMHTML'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToWorkspace: false
    delegateToDomain: false
  }
  // Export reports as PowerPoint presentations or PDF documents
  {
    name: 'ExportToPowerPoint'
    enabled: true
    delegateToWorkspace: false
    delegateToDomain: false
  }
  // Export reports as Word documents
  {
    name: 'ExportToWord'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToWorkspace: false
    delegateToDomain: false
  }
  // Export reports as XML documents
  {
    name: 'ExportToXML'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToWorkspace: false
    delegateToDomain: false
  }
  // Copy and paste visuals
  {
    name: 'ExportVisualImageTenant'
    enabled: true
  }
  // Guest users can work with shared semantic models in their own tenants
  {
    name: 'ExternalDatasetSharingTenant'
    enabled: false
  }
  // Users can invite guest users to collaborate through item sharing and permissions
  {
    name: 'ExternalSharingV2'
    enabled: false
  }
  // Capacity admins and contributors can add and remove additional workloads
  {
    name: 'FabricAddPartnerWorkload'
    enabled: false
    properties: [
      {
        name: 'OnlyCapacityAdmins'
        value: 'false'
        type: 'Boolean'
      }
    ]
  }
  // Workspace admins can add and remove additional workloads (preview)
  {
    name: 'FabricAddWorkloadToWorkspace'
    enabled: false
  }
  // Product Feedback
  {
    name: 'FabricFeedbackTenantSwitch'
    enabled: true
  }
  // Users can create Fabric items
  {
    name: 'FabricGAWorkloads'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToCapacity: true
  }
  // Users can create Fabric managed identities (preview)
  {
    name: 'FabricManagedIdentityTenantSetting'
    enabled: false
  }
  // Users can be informed of upcoming conferences featuring Microsoft Fabric when they are logged in to Fabric
  {
    name: 'FabricPromotionTenantSwitch'
    enabled: true
  }
  // Workspace admins can develop partner workloads 
  {
    name: 'FabricThirdPartyWorkloads'
    enabled: false
  }
  // Force embedded-only hosting for static-hosted Fabric Apps (preview)
  {
    name: 'ForceEmbeddedOnlyForStaticHostedFabricApps'
    enabled: false
  }
  // Users can sync workspace items with GitHub repositories 
  {
    name: 'GitHubTenantSettings'
    enabled: false
    delegateToWorkspace: false
    delegateToCapacity: false
  }
  // Users can export items to Git repositories in other geographical locations
  {
    name: 'GitIntegrationCrossGeoTenantSwitch'
    enabled: false
    delegateToWorkspace: false
    delegateToCapacity: false
  }
  // Users can export workspace items with applied sensitivity labels to Git repositories
  {
    name: 'GitIntegrationSensitivityLabelsTenantSwitch'
    enabled: false
    delegateToWorkspace: false
    delegateToCapacity: false
  }
  // Users can synchronize workspace items with their Git repositories
  {
    name: 'GitIntegrationTenantSwitch'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
    delegateToWorkspace: false
    delegateToCapacity: false
  }
  // Google BigQuery SSO
  {
    name: 'GoogleBigQuerySSO'
    enabled: false
  }
  // Users can access a standalone, cross-item Power BI Copilot experience (preview)
  {
    name: 'ImmersiveTenantAdminSwitch'
    enabled: false
  }
  // Receive In-product notifications for service outages or incidents
  {
    name: 'InProductOutageNotification'
    enabled: true
    delegateToWorkspace: false
    delegateToCapacity: false
  }
  // Install template apps not listed in AppSource
  {
    name: 'InstallNonvalidatedTemplateApps'
    enabled: false
  }
  // Install template apps
  {
    name: 'InstallServiceApps'
    enabled: true
  }
  // Users can work with semantic models in Excel using a live connection
  {
    name: 'LiveConnection'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Azure Log Analytics connections for workspace administrators
  {
    name: 'LogAnalyticsAttachForWorkspaceAdmins'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Users can share Power BI visuals as Loop components (preview)
  {
    name: 'LoopIntegration'
    enabled: true
  }
  // Users can use Power BI Desktop for Apps (preview)
  {
    name: 'LyraDesktopTenantSwitch'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Share Fabric data with your Microsoft 365 services
  {
    name: 'M365DataSharing'
    enabled: true
    properties: [
      {
        name: 'M365DataSharingAcrossGeos'
        value: 'false'
        type: 'Boolean'
      }
    ]
  }
  // Fabric data agents can send operational metadata for observability in Microsoft Foundry
  {
    name: 'MicrosoftFoundryTelemetry'
    enabled: false
  }
  // ML models can serve real-time predictions from API endpoints (preview)
  {
    name: 'MLModelEndpointsTenantSwitch'
    enabled: false
  }
  // Users can create Monitoring items (preview)
  {
    name: 'MonitoringTenant'
    enabled: false
    delegateToCapacity: true
  }
  // Semantic model owners can choose to automatically update semantic models from files imported from OneDrive or SharePoint
  {
    name: 'ODSPRefreshEnforcementTenantAllowAutomaticUpdate'
    enabled: false
  }
  // Users can share links to Power BI files stored in OneDrive and SharePoint through Power BI Desktop
  {
    name: 'OneDriveSharePointAllowSharingTenantSetting'
    enabled: true
  }
  // Users can view Power BI files saved in OneDrive and SharePoint
  {
    name: 'OneDriveSharePointViewerIntegrationTenantSettingV2'
    enabled: true
  }
  // Users can find objects in search
  {
    name: 'OneLakeCatalogSubItemDiscovery'
    enabled: true
  }
  // Include end-user identifiers in OneLake diagnostic logs
  {
    name: 'OneLakeDiagnosticLogsEUII'
    enabled: true
  }
  // Users can sync data in OneLake with the OneLake File Explorer app
  {
    name: 'OneLakeFileExplorer'
    enabled: false
  }
  // Users can access data stored in OneLake with apps external to Fabric
  {
    name: 'OneLakeForThirdParty'
    enabled: false
  }
  // Allow XMLA endpoints and Analyze in Excel with on-premises semantic models
  {
    name: 'OnPremAnalyzeInExcel'
    enabled: false
  }
  // Users can create Ontology (preview) items
  {
    name: 'OntologyPreview'
    enabled: false
    delegateToCapacity: true
  }
  // Enable Oracle SSO
  {
    name: 'OracleSSO'
    enabled: false
  }
  // Workspace admins can turn on monitoring for their workspaces (preview)
  {
    name: 'PlatformMonitoringTenantSetting'
    enabled: true
    delegateToCapacity: true
  }
  // Policies (preview)
  // DECIDE - no default recommended. Currently: false
  // {
  //   name: 'PolicySetTenantSwitch'
  //   enabled: false
  //   delegateToCapacity: true
  // }
  // Create and use Scorecards
  {
    name: 'PowerBIGoalsTenant'
    enabled: true
  }
  // Users can use the Power BI Model Context Protocol server endpoints (preview)
  {
    name: 'PowerBIMCP'
    enabled: false
  }
  // Only show approved items in the standalone Copilot in Power BI experience (preview)
  {
    name: 'PreppedForCopilotContentDiscovery'
    enabled: true
    delegateToWorkspace: true
    delegateToDomain: true
  }
  // Print dashboards and reports
  {
    name: 'Printing'
    enabled: true
  }
  // Featured content
  {
    name: 'PromoteContent'
    enabled: true
  }
  // Publish apps to the entire organization
  {
    name: 'PublishContentPack'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Publish to web
  {
    name: 'PublishToWeb'
    enabled: false
    properties: [
      {
        name: 'CreateP2w'
        value: 'false'
        type: 'Boolean'
      }
    ]
  }
  // Review questions
  {
    name: 'QnaFeedbackLoop'
    enabled: true
  }
  // Synonym sharing
  {
    name: 'QnaLsdlSharing'
    enabled: true
  }
  // Scale out queries for large semantic models
  {
    name: 'QueryScaleOutTenant'
    enabled: true
  }
  // Allow Real-Time Dashboards to include embedded app visuals
  {
    name: 'RealTimeDashboardEmbeddedApp'
    enabled: false
  }
  // Redshift SSO
  {
    name: 'RedshiftSSO'
    enabled: false
  }
  // Block users from reassigning personal workspaces (My Workspace)
  {
    name: 'RestrictMyFolderCapacity'
    enabled: true
  }
  // Interact with and share R and Python visuals
  {
    name: 'RScriptVisual'
    enabled: false
  }
  // Detect anomalies in Real-Time Intelligence (Preview)
  {
    name: 'RTHAnomalyDetectionTenantSwitch'
    enabled: false
    delegateToCapacity: false
  }
  // Service principals can create workspaces, connections, and deployment pipelines
  {
    name: 'ServicePrincipalAccessGlobalAPIs'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Service principals can call Fabric public APIs
  {
    name: 'ServicePrincipalAccessPermissionAPIs'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Allow shareable links to grant access to everyone in your organization
  {
    name: 'ShareLinkToEntireOrg'
    enabled: false
  }
  // Enable Microsoft Teams integration
  {
    name: 'ShareToTeamsTenant'
    enabled: true
  }
  // All Power BI users can see "Set alert" button to create Fabric Activator alerts
  {
    name: 'ShowActivatorEntryPointsTenantSwitch'
    enabled: true
  }
  // Snowflake SSO
  {
    name: 'SnowflakeSSO'
    enabled: false
  }
  // Enable Starburst SSO
  {
    name: 'StarburstAadSSO'
    enabled: false
  }
  // Enable Power BI add-in for PowerPoint
  {
    name: 'StorytellingTenant'
    enabled: true
    enabledSecurityGroups: [
      {
        graphId: '<security-group-object-id>'
        name: '<security-group-name>'
      }
    ]
  }
  // Create template organizational apps
  {
    name: 'TemplatePublish'
    enabled: false
  }
  // Publish "Get Help" information
  {
    name: 'TenantSettingPublishGetHelpInfo'
    enabled: true
    properties: [
      {
        name: 'TrainingDocumentation'
        value: '<https://your-intranet/fabric-training>'
        type: 'Url'
      }
      {
        name: 'DiscussionForum'
        value: '<https://your-intranet/fabric-community>'
        type: 'Url'
      }
      {
        name: 'LicensingRequests'
        value: '<https://your-intranet/fabric-licence-request>'
        type: 'Url'
      }
      {
        name: 'HelpDesk'
        value: '<https://your-intranet/it-help>'
        type: 'Url'
      }
    ]
  }
  // Users can see and work with additional workloads not validated by Microsoft
  {
    name: 'ThirdPartyPrivateWorkloads'
    enabled: false
  }
  // Usage metrics for content creators
  {
    name: 'UsageMetrics'
    enabled: true
  }
  // Per-user data in usage metrics for content creators
  {
    name: 'UsageMetricsTrackUserLevelInfo'
    enabled: false
  }
  // Users can connect to data sources by using Apache Arrow database connectivity (ADBC)
  {
    name: 'UseAdbcByDefault'
    enabled: false
    delegateToWorkspace: true
  }
  // Use semantic models across workspaces
  {
    name: 'UseDatasetsAcrossWorkspaces'
    enabled: true
  }
  // Integration with SharePoint and Microsoft Lists
  {
    name: 'VisualizeListInPowerBI'
    enabled: true
  }
  // Web content on dashboard tiles
  {
    name: 'WebContentTilesTenant'
    enabled: false
  }
  // Users can edit semantic models in the Power BI service
  {
    name: 'WebModelingTenantSwitch'
    enabled: true
  }
  // Apply customer-managed keys
  {
    name: 'WorkspaceCmk'
    enabled: false
  }
]
