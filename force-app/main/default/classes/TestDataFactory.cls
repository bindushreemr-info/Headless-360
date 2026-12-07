/**
 * @description Shared test data builders for Apex unit tests.
 */
@isTest
public class TestDataFactory {
  public static final String MINIMUM_ACCESS_PROFILE = 'Minimum Access - Salesforce';

  public static Account createAccount(String name, Boolean doInsert) {
    Account acc = new Account(Name = name);
    if (doInsert) {
      insert acc;
    }
    return acc;
  }

  public static List<Case> createCases(
    Id accountId,
    String priority,
    String status,
    Integer count,
    Boolean doInsert
  ) {
    List<Case> cases = new List<Case>();
    for (Integer i = 0; i < count; i++) {
      cases.add(
        new Case(
          AccountId = accountId,
          Priority = priority,
          Status = status,
          Subject = 'Test Case ' + priority + ' ' + i
        )
      );
    }
    if (doInsert) {
      insert cases;
    }
    return cases;
  }

  /**
   * @description Returns a Case Status API value from the org instead of
   * hardcoding one.
   * @param closed true for a closed status, false for the default open status
   */
  public static String getCaseStatus(Boolean closed) {
    List<CaseStatus> statuses = [
      SELECT ApiName
      FROM CaseStatus
      WHERE IsClosed = :closed
      ORDER BY IsDefault DESC, SortOrder ASC
      LIMIT 1
    ];
    return statuses.isEmpty() ? null : statuses[0].ApiName;
  }

  public static User createUser(String profileName, Boolean doInsert) {
    Profile userProfile = [
      SELECT Id
      FROM Profile
      WHERE Name = :profileName
      LIMIT 1
    ];
    String unique =
      String.valueOf(DateTime.now().getTime()) +
      String.valueOf(Math.abs(Crypto.getRandomInteger()));
    String userName = 'u' + unique + '@test.headless360.invalid';
    User testUser = new User(
      ProfileId = userProfile.Id,
      LastName = 'Test User',
      Alias = unique.right(8),
      Email = userName,
      Username = userName,
      EmailEncodingKey = 'UTF-8',
      LanguageLocaleKey = 'en_US',
      LocaleSidKey = 'en_US',
      TimeZoneSidKey = 'UTC'
    );
    if (doInsert) {
      insert testUser;
    }
    return testUser;
  }
}
