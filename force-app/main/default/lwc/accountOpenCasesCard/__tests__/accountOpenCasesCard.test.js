import { createElement } from "lwc";
import AccountOpenCasesCard from "c/accountOpenCasesCard";
import getOpenCaseCounts from "@salesforce/apex/AccountOpenCasesController.getOpenCaseCounts";
import { getNavigateCalledWith } from "lightning/navigation";

jest.mock(
  "@salesforce/apex/AccountOpenCasesController.getOpenCaseCounts",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return {
      default: createApexTestWireAdapter(jest.fn())
    };
  },
  { virtual: true }
);

jest.mock(
  "@salesforce/label/c.AccountOpenCases_Title",
  () => ({ default: "Open Cases" }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_Loading",
  () => ({ default: "Loading open cases" }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_Empty",
  () => ({ default: "No open cases" }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_ErrorTitle",
  () => ({ default: "Error" }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_GenericError",
  () => ({ default: "Unable to load open cases." }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_Total",
  () => ({ default: "Total" }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_Other",
  () => ({ default: "Other priority" }),
  { virtual: true }
);
jest.mock(
  "@salesforce/label/c.AccountOpenCases_ViewCases",
  () => ({ default: "View {0} open {1} priority cases" }),
  { virtual: true }
);

const ACCOUNT_ID = "001000000000001AAA";

const SUMMARY = {
  highCount: 3,
  mediumCount: 2,
  lowCount: 1,
  otherCount: 0,
  totalCount: 6
};

const EMPTY_SUMMARY = {
  highCount: 0,
  mediumCount: 0,
  lowCount: 0,
  otherCount: 0,
  totalCount: 0
};

function createComponent() {
  const element = createElement("c-account-open-cases-card", {
    is: AccountOpenCasesCard
  });
  element.recordId = ACCOUNT_ID;
  document.body.appendChild(element);
  return element;
}

function flushPromises() {
  return Promise.resolve();
}

describe("c-account-open-cases-card", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("shows a spinner while loading", () => {
    const element = createComponent();
    const spinner = element.shadowRoot.querySelector("lightning-spinner");
    expect(spinner).not.toBeNull();
  });

  it("renders counts per priority and the total", async () => {
    const element = createComponent();
    getOpenCaseCounts.emit(SUMMARY);
    await flushPromises();

    const buttons = element.shadowRoot.querySelectorAll(
      "lightning-button[data-priority]"
    );
    expect(buttons.length).toBe(3);
    expect(buttons[0].label).toBe("3");
    expect(buttons[1].label).toBe("2");
    expect(buttons[2].label).toBe("1");
    expect(buttons[0].title).toBe("View 3 open High priority cases");

    const total = element.shadowRoot.querySelector('[data-id="total"]');
    expect(total.textContent).toBe("Total: 6");
    expect(element.shadowRoot.querySelector('[data-id="empty"]')).toBeNull();
    expect(element.shadowRoot.querySelector("lightning-spinner")).toBeNull();
  });

  it("shows the empty state when there are no open cases", async () => {
    const element = createComponent();
    getOpenCaseCounts.emit(EMPTY_SUMMARY);
    await flushPromises();

    const empty = element.shadowRoot.querySelector('[data-id="empty"]');
    expect(empty).not.toBeNull();
    expect(empty.textContent.trim()).toBe("No open cases");
    expect(element.shadowRoot.querySelector('[data-id="summary"]')).toBeNull();
  });

  it("shows the error state and no data when the call fails", async () => {
    const element = createComponent();
    getOpenCaseCounts.error({
      message: "Unable to load open cases. You may not have access to Cases."
    });
    await flushPromises();

    const error = element.shadowRoot.querySelector('[data-id="error"]');
    expect(error).not.toBeNull();
    expect(error.textContent).toContain("Unable to load open cases");
    expect(element.shadowRoot.querySelector('[data-id="summary"]')).toBeNull();
    expect(element.shadowRoot.querySelector('[data-id="total"]')).toBeNull();
  });

  it("navigates to the Account's Cases when a priority is clicked", async () => {
    const element = createComponent();
    getOpenCaseCounts.emit(SUMMARY);
    await flushPromises();

    const highButton = element.shadowRoot.querySelector(
      'lightning-button[data-priority="High"]'
    );
    highButton.click();

    const { pageReference } = getNavigateCalledWith();
    expect(pageReference.type).toBe("standard__recordRelationshipPage");
    expect(pageReference.attributes.recordId).toBe(ACCOUNT_ID);
    expect(pageReference.attributes.relationshipApiName).toBe("Cases");
    expect(pageReference.state.c__priority).toBe("High");
  });
});
