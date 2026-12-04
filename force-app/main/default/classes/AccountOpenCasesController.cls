/**
 * @description Provides counts of open Cases grouped by Priority for a single
 * Account. Used by the accountOpenCasesCard Lightning Web Component.
 * Runs in user mode so object, field and sharing access are enforced.
 */
public with sharing class AccountOpenCasesController {
  @TestVisible
  private static final String PRIORITY_HIGH = 'High';
  @TestVisible
  private static final String PRIORITY_MEDIUM = 'Medium';
  @TestVisible
  private static final String PRIORITY_LOW = 'Low';

  @TestVisible
  private static final String ERROR_MISSING_ACCOUNT = 'An Account Id is required to load open cases.';
  @TestVisible
  private static final String ERROR_QUERY_FAILED = 'Unable to load open cases. You may not have access to Cases.';

  /**
   * @description Returns open Case counts (IsClosed = false) for an Account,
   * grouped by Priority, plus a total. Uses one aggregate SOQL query.
   * @param accountId Id of the Account
   * @return OpenCasesSummary with per-priority counts and a total
   */
  @AuraEnabled(cacheable=true)
  public static OpenCasesSummary getOpenCaseCounts(Id accountId) {
    if (accountId == null) {
      throw buildException(ERROR_MISSING_ACCOUNT);
    }

    List<AggregateResult> results;
    try {
      results = [
        SELECT Priority, COUNT(Id) recordCount
        FROM Case
        WHERE AccountId = :accountId AND IsClosed = FALSE
        WITH USER_MODE
        GROUP BY Priority
      ];
    } catch (Exception e) {
      throw buildException(ERROR_QUERY_FAILED);
    }

    OpenCasesSummary summary = new OpenCasesSummary();
    for (AggregateResult result : results) {
      addCount(
        summary,
        (String) result.get('Priority'),
        (Integer) result.get('recordCount')
      );
    }
    return summary;
  }

  /**
   * @description Adds a priority count to the summary. Priorities other than
   * High, Medium and Low (including blank) are reported as "other".
   */
  @TestVisible
  private static void addCount(
    OpenCasesSummary summary,
    String priority,
    Integer recordCount
  ) {
    Integer safeCount = recordCount == null ? 0 : recordCount;
    if (priority == PRIORITY_HIGH) {
      summary.highCount += safeCount;
    } else if (priority == PRIORITY_MEDIUM) {
      summary.mediumCount += safeCount;
    } else if (priority == PRIORITY_LOW) {
      summary.lowCount += safeCount;
    } else {
      summary.otherCount += safeCount;
    }
    summary.totalCount += safeCount;
  }

  private static AuraHandledException buildException(String message) {
    AuraHandledException ex = new AuraHandledException(message);
    ex.setMessage(message);
    return ex;
  }

  /**
   * @description Open Case counts returned to the LWC.
   */
  public class OpenCasesSummary {
    @AuraEnabled
    public Integer highCount = 0;
    @AuraEnabled
    public Integer mediumCount = 0;
    @AuraEnabled
    public Integer lowCount = 0;
    @AuraEnabled
    public Integer otherCount = 0;
    @AuraEnabled
    public Integer totalCount = 0;
  }
}
