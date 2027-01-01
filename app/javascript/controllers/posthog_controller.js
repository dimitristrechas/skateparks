import { Controller } from "@hotwired/stimulus";

const CONSENT_KEY = "analytics_consent";
const ACCEPTED = "accepted";
const REJECTED = "rejected";

const COORDINATE_PARAMS = /([?&](?:lat|lng)=)[^&#\s"']*/g;

// Distance searches put the visitor's exact location in the URL, which many properties repeat.
function redactCoordinates(value) {
  if (typeof value === "string") return value.replace(COORDINATE_PARAMS, "$1redacted");
  if (Array.isArray(value)) return value.map(redactCoordinates);
  if (value && Object.getPrototypeOf(value) === Object.prototype) {
    return Object.fromEntries(Object.entries(value).map(([key, item]) => [key, redactCoordinates(item)]));
  }

  return value;
}

function filterEvent(event) {
  if (!event) return null;

  const url = event.properties?.$current_url || window.location.href;
  if (window.isPrivateAnalyticsUrl(url) || window.isPrivateAnalyticsUrl(window.location.href)) return null;

  // Replay data is compressed, so there is nothing to redact in it here.
  return event.event === "$snapshot" ? event : redactCoordinates(event);
}

export default class extends Controller {
  static targets = ["banner", "consentStatus", "consentAccept", "consentReject", "event"];

  static values = {
    apiKey: String,
    apiHost: String,
    uiHost: String,
  };

  connect() {
    const consent = localStorage.getItem(CONSENT_KEY);

    if (window.posthog && this.apiKeyValue) {
      this.initPosthog();
    }

    this.applyConsentState(consent);
    this.updateConsentStatus();
  }

  disconnect() {
    if (window.isPrivateAnalyticsUrl?.(window.location.href)) this.stopSessionRecording();
  }

  eventTargetConnected(element) {
    if (element.dataset.reported || document.documentElement.hasAttribute("data-turbo-preview")) return;

    // Turbo caches the attribute with the page, so going back does not report the event again.
    element.dataset.reported = "true";

    // On the first page load, targets connect before connect() has started PostHog.
    queueMicrotask(() => {
      window.posthog?.capture?.(element.dataset.eventName, JSON.parse(element.dataset.eventProperties));
    });
  }

  accept(event) {
    event.preventDefault();
    localStorage.setItem(CONSENT_KEY, ACCEPTED);
    this.enableAnalytics();
    this.hideBanner();
    this.updateConsentStatus();
  }

  reject(event) {
    event.preventDefault();
    localStorage.setItem(CONSENT_KEY, REJECTED);
    this.disableAnalytics();
    this.hideBanner();
    this.updateConsentStatus();
  }

  applyConsentState(consent) {
    if (consent === ACCEPTED) {
      this.enableAnalytics();
      this.hideBanner();
    } else if (consent === REJECTED) {
      this.disableAnalytics();
      this.hideBanner();
    } else {
      this.showBanner();
    }
  }

  initPosthog() {
    if (window.posthog.__loaded) return;

    window.posthog.init(this.apiKeyValue, {
      api_host: this.apiHostValue,
      ui_host: this.uiHostValue,
      // Don't add opt_out_capturing_by_default: on_reject then treats undecided visitors as rejected.
      cookieless_mode: "on_reject",
      capture_pageview: "history_change",
      person_profiles: "identified_only",
      disable_session_recording: true,
      before_send: filterEvent,
    });
  }

  enableAnalytics() {
    if (!window.posthog) return;

    window.posthog.set_config({
      persistence: "localStorage+cookie",
      disable_session_recording: false,
    });
    window.posthog.opt_in_capturing();
    this.startSessionRecording();
  }

  disableAnalytics() {
    if (!window.posthog) return;

    this.stopSessionRecording();
    window.posthog.set_config({
      persistence: "memory",
      disable_session_recording: true,
    });
    window.posthog.opt_out_capturing();
  }

  startSessionRecording() {
    if (typeof window.posthog?.startSessionRecording === "function") {
      window.posthog.startSessionRecording();
    }
  }

  stopSessionRecording() {
    if (typeof window.posthog?.stopSessionRecording === "function") {
      window.posthog.stopSessionRecording();
    }
  }

  showBanner() {
    if (this.hasBannerTarget) {
      this.bannerTarget.classList.remove("hidden");
    }
  }

  hideBanner() {
    if (this.hasBannerTarget) {
      this.bannerTarget.classList.add("hidden");
    }
  }

  updateConsentStatus() {
    if (!this.hasConsentStatusTarget) return;

    const consent = localStorage.getItem(CONSENT_KEY);
    const { consentStatusTarget } = this;
    const statusLabel = this.consentStatusLabel(consent, consentStatusTarget);

    consentStatusTarget.textContent = consentStatusTarget.dataset.currentChoiceLabel.replace("%{status}", statusLabel);

    this.updateConsentButtons(consent);
  }

  consentStatusLabel(consent, element) {
    if (consent === ACCEPTED) return element.dataset.acceptedLabel;
    if (consent === REJECTED) return element.dataset.rejectedLabel;

    return element.dataset.unsetLabel;
  }

  updateConsentButtons(consent) {
    if (this.hasConsentAcceptTarget) {
      this.consentAcceptTarget.setAttribute("aria-pressed", consent === ACCEPTED ? "true" : "false");
    }

    if (this.hasConsentRejectTarget) {
      this.consentRejectTarget.setAttribute("aria-pressed", consent === REJECTED ? "true" : "false");
    }
  }
}
