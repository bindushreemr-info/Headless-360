import { LightningElement, api, wire } from "lwc";
import { NavigationMixin } from "lightning/navigation";
import getOpenCaseCounts from "@salesforce/apex/AccountOpenCasesController.getOpenCaseCounts";

const PRIORITIES = [
  { priority: "High", field: "highCount" },
  { priority: "Medium", field: "mediumCount" },
  { priority: "Low", field: "lowCount" }
];

const LABELS = {
  title: "Open Cases",
  loading: "Loading open cases",
  empty: "No open cases",
  errorTitle: "Error",
  genericError: "Unable to load open cases.",
  total: "Total",
  other: "Other priority"
};

export default class AccountOpenCasesCard extends NavigationMixin(
  LightningElement
) {
  @api recordId;

  labels = LABELS;
  summary;
  error;
  isLoading = true;

  @wire(getOpenCaseCounts, { accountId: "$recordId" })
  wiredCounts({ data, error }) {
    if (data) {
      this.summary = data;
      this.error = undefined;
      this.isLoading = false;
    } else if (error) {
      this.summary = undefined;
      this.error = error;
      this.isLoading = false;
    }
  }

  get cardTitle() {
    return LABELS.title;
  }

  get hasError() {
    return !!this.error;
  }

  get errorMessage() {
    const err = this.error;
    if (!err) {
      return "";
    }
    if (err.body) {
      if (Array.isArray(err.body)) {
        return err.body.map((e) => e.message).join(", ");
      }
      if (typeof err.body.message === "string") {
        return err.body.message;
      }
    }
    if (typeof err.message === "string") {
      return err.message;
    }
    return LABELS.genericError;
  }

  get totalCount() {
    return this.summary && this.summary.totalCount
      ? this.summary.totalCount
      : 0;
  }

  get isEmpty() {
    return this.totalCount === 0;
  }

  get priorityRows() {
    return PRIORITIES.map(({ priority, field }) => {
      const count = (this.summary && this.summary[field]) || 0;
      return {
        priority,
        label: priority,
        count,
        countLabel: String(count),
        isDisabled: count === 0,
        ariaLabel: `View ${count} open ${priority} priority cases`
      };
    });
  }

  get otherCount() {
    return (this.summary && this.summary.otherCount) || 0;
  }

  get hasOther() {
    return this.otherCount > 0;
  }

  get otherText() {
    return `${LABELS.other}: ${this.otherCount}`;
  }

  get totalText() {
    return `${LABELS.total}: ${this.totalCount}`;
  }

  handlePriorityClick(event) {
    const priority = event.target.dataset.priority;
    // Lightning list views cannot be filtered dynamically by URL, so open the
    // Account's Cases related list (already filtered to this Account).
    this[NavigationMixin.Navigate]({
      type: "standard__recordRelationshipPage",
      attributes: {
        recordId: this.recordId,
        objectApiName: "Account",
        relationshipApiName: "Cases",
        actionName: "view"
      },
      state: {
        c__priority: priority
      }
    });
  }
}
