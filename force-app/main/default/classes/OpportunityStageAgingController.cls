/**
 * @description Returns how long an Opportunity has been in its current stage
 * and whether it is over the limit configured in Stage_Aging_Setting__mdt.
 * Used by the opportunityStageAgingCard Lightning Web Component.
 * The Opportunity query runs in user mode so object, field and sharing
 * access are enforced.
 */
public with sharing class OpportunityStageAgingController {
  @TestVisible
  private static final String SETTING_NAME = 'Default';

  /**
   * Used only when the Stage_Aging_Setting__mdt "Default" record is missing
   * or blank. The normal limit always comes from Custom Metadata.
   */
  @TestVisible
  private static final Integer FALLBACK_MAX_DAYS = 14;

  @TestVisible
  private static final String ERROR_MISSING_RECORD = 'An Opportunity Id is required.';
  @TestVisible
  private static final String ERROR_NOT_FOUND = 'The Opportunity was not found or you do not have access to it.';
  @TestVisible
  private static final String ERROR_QUERY_FAILED = 'Unable to load stage aging. You may not have access to Opportunities.';

  /** Lets tests control the threshold without depending on org data. */
  @TestVisible
  private static Boolean useThresholdOverride = false;
  @TestVisible
  private static Decimal thresholdOverride;

  /**
   * @description Returns stage aging details for one Opportunity.
   * @param opportunityId Id of the Opportunity
   * @return StageAgingResult wrapper (no raw SObject)
   */
  @AuraEnabled(cacheable=true)
  public static StageAgingResult getStageAging(Id opportunityId) {
    if (opportunityId == null) {
      throw buildException(ERROR_MISSING_RECORD);
    }

    List<Opportunity> opportunities;
    try {
      opportunities = [
        SELECT toLabel(StageName), IsClosed, LastStageChangeDate, CreatedDate
        FROM Opportunity
        WHERE Id = :opportunityId
        WITH USER_MODE
        LIMIT 1
      ];
    } catch (Exception e) {
      throw buildException(ERROR_QUERY_FAILED);
    }

    if (opportunities.isEmpty()) {
      throw buildException(ERROR_NOT_FOUND);
    }

    Opportunity opp = opportunities[0];
    return buildResult(
      opp.StageName,
      opp.IsClosed,
      opp.LastStageChangeDate,
      opp.CreatedDate,
      Date.today()
    );
  }

  /**
   * @description Builds the result from plain values so tests can pass
   * controlled dates (LastStageChangeDate is read-only).
   */
  @TestVisible
  private static StageAgingResult buildResult(
    String stageName,
    Boolean isClosed,
    Datetime lastStageChangeDate,
    Datetime createdDate,
    Date today
  ) {
    StageAgingResult result = new StageAgingResult();
    result.stageName = stageName;
    result.isClosed = isClosed == true;
    if (result.isClosed) {
      return result;
    }

    Decimal configured = loadConfiguredThreshold();
    result.usesDefaultThreshold = configured == null;
    result.threshold = configured == null
      ? FALLBACK_MAX_DAYS
      : configured.intValue();
    result.daysInStage = calculateDaysInStage(
      lastStageChangeDate,
      createdDate,
      today
    );
    result.isOverdue = result.daysInStage > result.threshold;
    return result;
  }

  /**
   * @description Days from the stage start date (LastStageChangeDate, or
   * CreatedDate when it is blank) to today, in the running user's time zone.
   */
  @TestVisible
  private static Integer calculateDaysInStage(
    Datetime lastStageChangeDate,
    Datetime createdDate,
    Date today
  ) {
    Datetime startedAt = lastStageChangeDate != null
      ? lastStageChangeDate
      : createdDate;
    if (startedAt == null || today == null) {
      return 0;
    }
    Integer days = startedAt.date().daysBetween(today);
    return days < 0 ? 0 : days;
  }

  /**
   * @description Reads Default_Max_Days__c from the "Default" setting.
   * Returns null when the record or value is missing.
   */
  @TestVisible
  private static Decimal loadConfiguredThreshold() {
    if (useThresholdOverride) {
      return thresholdOverride;
    }
    List<Stage_Aging_Setting__mdt> settings = [
      SELECT Default_Max_Days__c
      FROM Stage_Aging_Setting__mdt
      WHERE DeveloperName = :SETTING_NAME
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    return settings.isEmpty() ? null : settings[0].Default_Max_Days__c;
  }

  private static AuraHandledException buildException(String message) {
    AuraHandledException ex = new AuraHandledException(message);
    ex.setMessage(message);
    return ex;
  }

  /**
   * @description Stage aging details returned to the LWC.
   */
  public class StageAgingResult {
    @AuraEnabled
    public String stageName;
    @AuraEnabled
    public Integer daysInStage;
    @AuraEnabled
    public Integer threshold;
    @AuraEnabled
    public Boolean isOverdue = false;
    @AuraEnabled
    public Boolean isClosed = false;
    @AuraEnabled
    public Boolean usesDefaultThreshold = false;
  }
}
