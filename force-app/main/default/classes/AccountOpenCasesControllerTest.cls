@isTest
private class AccountOpenCasesControllerTest {
  private static final String ACCOUNT_WITH_CASES = 'HEAD13 Account With Cases';
  private static final String ACCOUNT_WITHOUT_CASES = 'HEAD13 Account Without Cases';

  @TestSetup
  static void setupData() {
    Account withCases = TestDataFactory.createAccount(ACCOUNT_WITH_CASES, false);
    Account withoutCases = TestDataFactory.createAccount(ACCOUNT_WITHOUT_CASES, false);
    insert new List<Account>{ withCases, withoutCases };

    String openStatus = TestDataFactory.getCaseStatus(false);
    String closedStatus = TestDataFactory.getCaseStatus(true);

    List<Case> cases = new List<Case>();
    cases.addAll(TestDataFactory.createCases(withCases.Id, 'High', openStatus, 3, false));
    cases.addAll(TestDataFactory.createCases(withCases.Id, 'Medium', openStatus, 2, false));
    cases.addAll(TestDataFactory.createCases(withCases.Id, 'Low', openStatus, 1, false));
    // Closed cases must not be counted
    cases.addAll(TestDataFactory.createCases(withCases.Id, 'High', closedStatus, 2, false));
    // Closed case on the empty account must not be counted either
    cases.addAll(TestDataFactory.createCases(withoutCases.Id, 'Low', closedStatus, 1, false));
    insert cases;
  }

  private static Id getAccountId(String name) {
    return [SELECT Id FROM Account WHERE Name = :name LIMIT 1].Id;
  }

  @isTest
  static void returnsCountsPerPriorityAndTotal() {
    Id accountId = getAccountId(ACCOUNT_WITH_CASES);

    Test.startTest();
    AccountOpenCasesController.OpenCasesSummary summary = AccountOpenCasesController.getOpenCaseCounts(accountId);
    Test.stopTest();

    Assert.areEqual(3, summary.highCount, 'High count should match open High cases');
    Assert.areEqual(2, summary.mediumCount, 'Medium count should match open Medium cases');
    Assert.areEqual(1, summary.lowCount, 'Low count should match open Low cases');
    Assert.areEqual(0, summary.otherCount, 'No cases with other priorities');
    Assert.areEqual(6, summary.totalCount, 'Total should exclude closed cases');
  }

  @isTest
  static void returnsZeroForAccountWithoutOpenCases() {
    Id accountId = getAccountId(ACCOUNT_WITHOUT_CASES);

    Test.startTest();
    AccountOpenCasesController.OpenCasesSummary summary = AccountOpenCasesController.getOpenCaseCounts(accountId);
    Test.stopTest();

    Assert.areEqual(0, summary.totalCount, 'Account with only closed cases should have no open cases');
    Assert.areEqual(0, summary.highCount, 'High count should be zero');
    Assert.areEqual(0, summary.mediumCount, 'Medium count should be zero');
    Assert.areEqual(0, summary.lowCount, 'Low count should be zero');
  }

  @isTest
  static void throwsWhenAccountIdIsNull() {
    String message;

    Test.startTest();
    try {
      AccountOpenCasesController.getOpenCaseCounts(null);
    } catch (AuraHandledException e) {
      message = e.getMessage();
    }
    Test.stopTest();

    Assert.areEqual(
      AccountOpenCasesController.ERROR_MISSING_ACCOUNT,
      message,
      'A null Account Id should raise a handled error'
    );
  }

  @isTest
  static void handlesBulkOpenCases() {
    Account bulkAccount = TestDataFactory.createAccount('HEAD13 Bulk Account', true);
    String openStatus = TestDataFactory.getCaseStatus(false);
    List<Case> cases = new List<Case>();
    cases.addAll(TestDataFactory.createCases(bulkAccount.Id, 'High', openStatus, 100, false));
    cases.addAll(TestDataFactory.createCases(bulkAccount.Id, 'Medium', openStatus, 60, false));
    cases.addAll(TestDataFactory.createCases(bulkAccount.Id, 'Low', openStatus, 40, false));
    insert cases;

    Test.startTest();
    AccountOpenCasesController.OpenCasesSummary summary = AccountOpenCasesController.getOpenCaseCounts(bulkAccount.Id);
    Integer queriesUsed = Limits.getQueries();
    Test.stopTest();

    Assert.areEqual(100, summary.highCount, 'Bulk High count');
    Assert.areEqual(60, summary.mediumCount, 'Bulk Medium count');
    Assert.areEqual(40, summary.lowCount, 'Bulk Low count');
    Assert.areEqual(200, summary.totalCount, 'Bulk total should be 200');
    Assert.areEqual(1, queriesUsed, 'Controller should use exactly one SOQL query');
  }

  @isTest
  static void countsUnknownPrioritiesAsOther() {
    AccountOpenCasesController.OpenCasesSummary summary = new AccountOpenCasesController.OpenCasesSummary();

    Test.startTest();
    AccountOpenCasesController.addCount(summary, null, 4);
    AccountOpenCasesController.addCount(summary, 'Critical', 1);
    AccountOpenCasesController.addCount(summary, 'High', null);
    Test.stopTest();

    Assert.areEqual(5, summary.otherCount, 'Blank and unknown priorities count as other');
    Assert.areEqual(0, summary.highCount, 'Null count is treated as zero');
    Assert.areEqual(5, summary.totalCount, 'Total includes other priorities');
  }

  @isTest
  static void userWithoutCaseAccessGetsNoData() {
    Id accountId = getAccountId(ACCOUNT_WITH_CASES);
    User noAccessUser = TestDataFactory.createUser(
      TestDataFactory.MINIMUM_ACCESS_PROFILE,
      true
    );

    String message;
    AccountOpenCasesController.OpenCasesSummary summary;

    Test.startTest();
    System.runAs(noAccessUser) {
      try {
        summary = AccountOpenCasesController.getOpenCaseCounts(accountId);
      } catch (AuraHandledException e) {
        message = e.getMessage();
      }
    }
    Test.stopTest();

    if (message != null) {
      Assert.areEqual(
        AccountOpenCasesController.ERROR_QUERY_FAILED,
        message,
        'User without Case access should receive the handled error'
      );
    } else {
      Assert.areEqual(0, summary.totalCount, 'User without Case access must not see any case counts');
    }
  }
}
