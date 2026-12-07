import { createElement } from "lwc";
import OpportunityStageAgingCard from "c/opportunityStageAgingCard";
import getStageAging from "@salesforce/apex/OpportunityStageAgingController.getStageAging";

jest.mock(
  "@salesforce/apex/OpportunityStageAgingController.getStageAging",
  () => {
    const { createApexTestWireAdapter } = require("@salesforce/sfdx-lwc-jest");
    return {
      default: createApexTestWireAdapter(jest.fn())
    };
  },
  { virtual: true }
);

const OPPORTUNITY_ID = "006000000000001AAA";

const WITHIN_LIMIT = {
  stageName: "Prospecting",
  daysInStage: 5,
  threshold: 14,
  isOverdue: false,
  isClosed: false,
  usesDefaultThreshold: false
};

const OVERDUE = {
  ...WITHIN_LIMIT,
  daysInStage: 20,
  isOverdue: true
};

const CLOSED = {
  stageName: "Closed Won",
  daysInStage: null,
  threshold: null,
  isOverdue: false,
  isClosed: true,
  usesDefaultThreshold: false
};

function createComponent() {
  const element = createElement("c-opportunity-stage-aging-card", {
    is: OpportunityStageAgingCard
  });
  element.recordId = OPPORTUNITY_ID;
  document.body.appendChild(element);
  return element;
}

function flushPromises() {
  return Promise.resolve();
}

function query(element, dataId) {
  return element.shadowRoot.querySelector(`[data-id="${dataId}"]`);
}

describe("c-opportunity-stage-aging-card", () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it("shows a spinner while loading", () => {
    const element = createComponent();
    expect(element.shadowRoot.querySelector("lightning-spinner")).not.toBeNull();
    expect(query(element, "aging")).toBeNull();
  });

  it("shows days in stage and Within limit at or below the threshold", async () => {
    const element = createComponent();
    getStageAging.emit(WITHIN_LIMIT);
    await flushPromises();

    expect(query(element, "stage").textContent).toBe("Prospecting");
    expect(query(element, "days").textContent).toBe("5 days");
    expect(query(element, "threshold").textContent).toBe("14 days");
    expect(query(element, "status-badge").label).toBe("Within limit");
    expect(query(element, "status-detail").textContent).toBe(
      "9 days left before the limit"
    );
    expect(query(element, "fallback-note")).toBeNull();
    expect(element.shadowRoot.querySelector("lightning-spinner")).toBeNull();
  });

  it("shows the Overdue warning above the threshold", async () => {
    const element = createComponent();
    getStageAging.emit(OVERDUE);
    await flushPromises();

    expect(query(element, "days").textContent).toBe("20 days");
    expect(query(element, "status-badge").label).toBe("Overdue");
    expect(query(element, "status-detail").textContent).toBe(
      "6 days over the limit"
    );
  });

  it("shows the closed state and no aging for a closed Opportunity", async () => {
    const element = createComponent();
    getStageAging.emit(CLOSED);
    await flushPromises();

    const closed = query(element, "closed");
    expect(closed).not.toBeNull();
    expect(closed.textContent.trim()).toBe("Opportunity is closed");
    expect(query(element, "days")).toBeNull();
    expect(query(element, "status-badge")).toBeNull();
  });

  it("shows a note when the default threshold is used", async () => {
    const element = createComponent();
    getStageAging.emit({ ...WITHIN_LIMIT, usesDefaultThreshold: true });
    await flushPromises();

    expect(query(element, "fallback-note")).not.toBeNull();
  });

  it("shows the error state and no data when the call fails", async () => {
    const element = createComponent();
    getStageAging.error({
      message:
        "Unable to load stage aging. You may not have access to Opportunities."
    });
    await flushPromises();

    const error = query(element, "error");
    expect(error).not.toBeNull();
    expect(error.textContent).toContain("Unable to load stage aging");
    expect(query(element, "aging")).toBeNull();
    expect(query(element, "closed")).toBeNull();
  });
});
