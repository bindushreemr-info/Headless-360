import { LightningElement, api, wire } from "lwc";
import getStageAging from "@salesforce/apex/OpportunityStageAgingController.getStageAging";

const LABELS = {
  title: "Stage Aging",
  loading: "Loading stage aging",
  errorTitle: "Error",
  genericError: "Unable to load stage aging.",
  closed: "Opportunity is closed",
  currentStage: "Current stage",
  daysInStage: "Days in stage",
  limit: "Limit",
  withinLimit: "Within limit",
  overdue: "Overdue",
  fallbackNote:
    "No Stage Aging setting was found, so the default limit is used."
};

function formatDays(count) {
  return `${count} ${count === 1 ? "day" : "days"}`;
}

export default class OpportunityStageAgingCard extends LightningElement {
  @api recordId;

  labels = LABELS;
  result;
  error;
  isLoading = true;

  @wire(getStageAging, { opportunityId: "$recordId" })
  wiredAging({ data, error }) {
    if (data) {
      this.result = data;
      this.error = undefined;
      this.isLoading = false;
    } else if (error) {
      this.result = undefined;
      this.error = error;
      this.isLoading = false;
    }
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

  get isClosed() {
    return !!(this.result && this.result.isClosed);
  }

  get stageName() {
    return (this.result && this.result.stageName) || "";
  }

  get daysInStage() {
    return (this.result && this.result.daysInStage) || 0;
  }

  get threshold() {
    return (this.result && this.result.threshold) || 0;
  }

  get isOverdue() {
    return !!(this.result && this.result.isOverdue);
  }

  get usesDefaultThreshold() {
    return !!(this.result && this.result.usesDefaultThreshold);
  }

  get daysText() {
    return formatDays(this.daysInStage);
  }

  get thresholdText() {
    return formatDays(this.threshold);
  }

  get statusLabel() {
    return this.isOverdue ? LABELS.overdue : LABELS.withinLimit;
  }

  get statusIcon() {
    return this.isOverdue ? "utility:warning" : "utility:success";
  }

  get statusBadgeClass() {
    return this.isOverdue ? "slds-theme_warning" : "slds-theme_success";
  }

  get statusDetail() {
    if (this.isOverdue) {
      return `${formatDays(this.daysInStage - this.threshold)} over the limit`;
    }
    return `${formatDays(this.threshold - this.daysInStage)} left before the limit`;
  }
}
