import { installMonitoringAgent } from "../src/background/monitoring";
import {
  settingsKey,
  validateSettings,
  type Settings,
} from "../src/shared/monitoring/contracts";

installMonitoringAgent(async () => {
  try {
    const settings = (await browser.storage.managed.get(settingsKey))[settingsKey];
    if (settings?.enabled === false) return settings as Settings;
    if (settings?.enabled === true) return validateSettings(settings as Settings);
  } catch {
    // Report managed storage failures without logging the configuration.
  }
  console.error("Burbot monitoring settings are missing or invalid.");
  throw new Error("Invalid managed monitoring settings.");
});
