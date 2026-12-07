@isTest
private class OpportunityStageAgingControllerTest {
  private static final String MINIMUM_ACCESS_PROFILE = 'Minimum Access - Salesforce';

  private static String getStageName(Boolean isClosed) {
    return [
      SELECT ApiName
      FROM OpportunityStage
      WHERE IsActive = TRUE AND IsClosed = :isClosed
      ORDER BY SortOrder
      LIMIT 1
    ]
    .ApiName;
  }

  private static Opportunity createOpportunity(Boolean isClosed) {
    Opportunity opp = new Opportunity(
      Name = 'HEAD15 Test Opportunity',
      StageName = getStageName(isClosed),
      CloseDate = Date.today().addDays(30)
    );
    insert opp;
    return opp;
  }

  private static void setThreshold(Decimal value) {
    OpportunityStageAgingController.useThresholdOverride = true;
    OpportunityStageAgingController.thresholdOverride = value;
  }

  private static Datetime daysAgo(Integer days) {
    return Datetime.newInstance(
      Date.today().addDays(-days),
      Time.newInstance(12, 0, 0, 0)
    );
  }

  @isTest
  static void showsWithinLimitBelowThreshold() {
    setThreshold(14);

    Test.startTest();
    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      daysAgo(5),
      daysAgo(30),
      Date.today()
    );
    Test.stopTest();

    Assert.areEqual('Prospecting', result.stageName, 'Stage name');
    Assert.areEqual(5, result.daysInStage, 'Days from LastStageChangeDate');
    Assert.areEqual(14, result.threshold, 'Threshold from settings');
    Assert.isFalse(result.isOverdue, '5 of 14 days is within limit');
    Assert.isFalse(result.isClosed, 'Open Opportunity');
    Assert.isFalse(result.usesDefaultThreshold, 'Setting was found');
  }

  @isTest
  static void showsWithinLimitAtThreshold() {
    setThreshold(14);

    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      daysAgo(14),
      daysAgo(30),
      Date.today()
    );

    Assert.areEqual(14, result.daysInStage, 'Days at the limit');
    Assert.isFalse(result.isOverdue, 'At the threshold is within limit');
  }

  @isTest
  static void showsOverdueAboveThreshold() {
    setThreshold(14);

    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      daysAgo(20),
      daysAgo(30),
      Date.today()
    );

    Assert.areEqual(20, result.daysInStage, 'Days in stage');
    Assert.isTrue(result.isOverdue, '20 of 14 days is overdue');
  }

  @isTest
  static void usesCreatedDateWhenStageDateIsNull() {
    setThreshold(14);

    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      null,
      daysAgo(9),
      Date.today()
    );

    Assert.areEqual(9, result.daysInStage, 'Days counted from CreatedDate');
  }

  @isTest
  static void usesChangedThresholdWithoutCodeChange() {
    setThreshold(30);

    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      daysAgo(20),
      daysAgo(30),
      Date.today()
    );

    Assert.areEqual(30, result.threshold, 'New threshold is used');
    Assert.isFalse(result.isOverdue, '20 of 30 days is within limit');
  }

  @isTest
  static void fallsBackWhenThresholdRecordIsMissing() {
    setThreshold(null);

    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      daysAgo(20),
      daysAgo(30),
      Date.today()
    );

    Assert.areEqual(
      OpportunityStageAgingController.FALLBACK_MAX_DAYS,
      result.threshold,
      'Fallback threshold is used'
    );
    Assert.isTrue(result.usesDefaultThreshold, 'Component shows a note');
    Assert.isTrue(result.isOverdue, '20 days is over the fallback limit');
  }

  @isTest
  static void closedOpportunityHasNoAging() {
    setThreshold(14);

    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Closed Won',
      true,
      daysAgo(40),
      daysAgo(60),
      Date.today()
    );

    Assert.isTrue(result.isClosed, 'Closed Opportunity');
    Assert.isNull(result.daysInStage, 'No aging for closed Opportunity');
    Assert.isNull(result.threshold, 'No threshold for closed Opportunity');
    Assert.isFalse(result.isOverdue, 'Closed is never overdue');
  }

  @isTest
  static void handlesMissingAndFutureDates() {
    Assert.areEqual(
      0,
      OpportunityStageAgingController.calculateDaysInStage(
        null,
        null,
        Date.today()
      ),
      'No dates gives zero days'
    );
    Assert.areEqual(
      0,
      OpportunityStageAgingController.calculateDaysInStage(
        daysAgo(-3),
        null,
        Date.today()
      ),
      'Future date gives zero days'
    );
  }

  @isTest
  static void readsThresholdFromCustomMetadata() {
    OpportunityStageAgingController.useThresholdOverride = false;

    Test.startTest();
    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.buildResult(
      'Prospecting',
      false,
      daysAgo(1),
      daysAgo(1),
      Date.today()
    );
    Test.stopTest();

    // Does not depend on the org's configured value, only that one is used.
    Assert.isNotNull(result.threshold, 'A threshold is always returned');
    Assert.isTrue(result.threshold > 0, 'Threshold is positive');
  }

  @isTest
  static void returnsAgingForOpenOpportunity() {
    Opportunity opp = createOpportunity(false);
    setThreshold(14);

    Test.startTest();
    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.getStageAging(
      opp.Id
    );
    Integer queriesUsed = Limits.getQueries();
    Test.stopTest();

    Assert.isFalse(result.isClosed, 'Open Opportunity');
    Assert.areEqual(0, result.daysInStage, 'Created today');
    Assert.isFalse(result.isOverdue, 'New Opportunity is within limit');
    Assert.isNotNull(result.stageName, 'Stage name returned');
    Assert.areEqual(1, queriesUsed, 'One Opportunity query (threshold overridden)');
  }

  @isTest
  static void returnsClosedForClosedOpportunity() {
    Opportunity opp = createOpportunity(true);

    Test.startTest();
    OpportunityStageAgingController.StageAgingResult result = OpportunityStageAgingController.getStageAging(
      opp.Id
    );
    Test.stopTest();

    Assert.isTrue(result.isClosed, 'Closed Opportunity');
    Assert.isNull(result.daysInStage, 'No aging for closed Opportunity');
  }

  @isTest
  static void throwsWhenIdIsNull() {
    String message;
    try {
      OpportunityStageAgingController.getStageAging(null);
    } catch (AuraHandledException e) {
      message = e.getMessage();
    }
    Assert.areEqual(
      OpportunityStageAgingController.ERROR_MISSING_RECORD,
      message,
      'Null Id raises a handled error'
    );
  }

  @isTest
  static void throwsWhenOpportunityNotFound() {
    Opportunity opp = createOpportunity(false);
    Id deletedId = opp.Id;
    delete opp;

    String message;
    Test.startTest();
    try {
      OpportunityStageAgingController.getStageAging(deletedId);
    } catch (AuraHandledException e) {
      message = e.getMessage();
    }
    Test.stopTest();

    Assert.areEqual(
      OpportunityStageAgingController.ERROR_NOT_FOUND,
      message,
      'Missing Opportunity raises a handled error'
    );
  }

  @isTest
  static void userWithoutAccessGetsErrorAndNoData() {
    User noAccessUser;
    System.runAs(new User(Id = UserInfo.getUserId())) {
      Profile minimumAccess = [
        SELECT Id
        FROM Profile
        WHERE Name = :MINIMUM_ACCESS_PROFILE
        LIMIT 1
      ];
      String uniqueKey =
        UserInfo.getOrganizationId() +
        String.valueOf(Math.abs(Crypto.getRandomInteger()));
      noAccessUser = new User(
        Alias = 'h15na',
        Email = 'head15.noaccess@example.com',
        Username = 'head15.noaccess.' + uniqueKey + '@example.com',
        LastName = 'NoAccess',
        EmailEncodingKey = 'UTF-8',
        LanguageLocaleKey = 'en_US',
        LocaleSidKey = 'en_US',
        TimeZoneSidKey = 'GMT',
        ProfileId = minimumAccess.Id
      );
      insert noAccessUser;
    }
    Opportunity opp = createOpportunity(false);

    String message;
    OpportunityStageAgingController.StageAgingResult result;
    Test.startTest();
    System.runAs(noAccessUser) {
      try {
        result = OpportunityStageAgingController.getStageAging(opp.Id);
      } catch (AuraHandledException e) {
        message = e.getMessage();
      }
    }
    Test.stopTest();

    Assert.isNull(result, 'No data is returned to a user without access');
    Assert.isTrue(
      message == OpportunityStageAgingController.ERROR_QUERY_FAILED ||
      message == OpportunityStageAgingController.ERROR_NOT_FOUND,
      'User without access receives a handled error'
    );
  }
}
