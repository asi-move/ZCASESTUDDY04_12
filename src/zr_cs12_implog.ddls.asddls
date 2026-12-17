@AccessControl.authorizationCheck: #MANDATORY
@Metadata.allowExtensions: true
@ObjectModel.sapObjectNodeType.name: 'ZCS12_IMPLOG'
@EndUserText.label: '###GENERATED Core Data Service Entity'
define root view entity ZR_CS12_IMPLOG
  as select from ZCS12_IMPLOG
{
  key log_uuid as LogUUID,
  created_at as CreatedAt,
  record_id as RecordID,
  company_raw as CompanyRaw,
  raw_line as RawLine,
  error_message as ErrorMessage,
  @Semantics.user.createdBy: true
  local_created_by as LocalCreatedBy,
  @Semantics.systemDateTime.createdAt: true
  local_created_at as LocalCreatedAt,
  @Semantics.user.localInstanceLastChangedBy: true
  local_last_changed_by as LocalLastChangedBy,
  @Semantics.systemDateTime.localInstanceLastChangedAt: true
  local_last_changed_at as LocalLastChangedAt,
  @Semantics.systemDateTime.lastChangedAt: true
  last_changed_at as LastChangedAt
}
