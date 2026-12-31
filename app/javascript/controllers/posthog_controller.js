import { Controller } from "@hotwired/stimulus";

const CONSENT_KEY = "analytics_consent";
const ACCEPTED = "accepted";
const REJECTED = "rejected";

// Module state survives Turbo visits, so the banner is reported once per full page load.
let bannerReported = false;

function dropPrivatePageEvents(event) {
  const url = event?.properties?.$current_url || window.location.href;

  return window.isPrivateAnalyticsUrl(url) || window.isPrivateAnalyticsUrl(window.location.href) ? null : event;
}

// Umami needs no consent, so it can also count visitors who never answer the banner.
function trackConsentEvent(name) {
  if (window.umami) {
    window.umami.track(name);
    return;
  }

  document
    .querySelector("script[data-website-id]")
    ?.addEventListener("load", () => window.umami?.track(name), { once: true });
}

export default class extends Controller {
  static targets = ["banner", "consentStatus", "consentAccept", "consentReject"];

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

  accept(event) {
    event.preventDefault();
    this.reportFirstChoice("consent-accepted");
    localStorage.setItem(CONSENT_KEY, ACCEPTED);
    this.enableAnalytics();
    this.hideBanner();
    this.updateConsentStatus();
  }

  reject(event) {
    event.preventDefault();
    this.reportFirstChoice("consent-rejected");
    localStorage.setItem(CONSENT_KEY, REJECTED);
    this.disableAnalytics();
    this.hideBanner();
    this.updateConsentStatus();
  }

  reportFirstChoice(name) {
    if (!localStorage.getItem(CONSENT_KEY)) trackConsentEvent(name);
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
      before_send: dropPrivatePageEvents,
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

      if (!bannerReported) {
        bannerReported = true;
        trackConsentEvent("consent-banner-shown");
      }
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
