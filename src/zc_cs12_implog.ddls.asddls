@Metadata.allowExtensions: true
@Metadata.ignorePropagatedAnnotations: true
@Endusertext: {
  Label: '###GENERATED Core Data Service Entity'
}
@Objectmodel: {
  Sapobjectnodetype.Name: 'ZCS12_IMPLOG'
}
@AccessControl.authorizationCheck: #MANDATORY
define root view entity ZC_CS12_IMPLOG
  provider contract TRANSACTIONAL_QUERY
  as projection on ZR_CS12_IMPLOG
  association [1..1] to ZR_CS12_IMPLOG as _BaseEntity on $projection.LOGUUID = _BaseEntity.LOGUUID
{
  key LogUUID,
  CreatedAt,
  RecordID,
  CompanyRaw,
  RawLine,
  ErrorMessage,
  @Semantics: {
    User.Createdby: true
  }
  LocalCreatedBy,
  @Semantics: {
    Systemdatetime.Createdat: true
  }
  LocalCreatedAt,
  @Semantics: {
    User.Localinstancelastchangedby: true
  }
  LocalLastChangedBy,
  @Semantics: {
    Systemdatetime.Localinstancelastchangedat: true
  }
  LocalLastChangedAt,
  @Semantics: {
    Systemdatetime.Lastchangedat: true
  }
  LastChangedAt,
  _BaseEntity
}
