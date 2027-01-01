import en from "./locales/en.js";
import zh from "./locales/zh.js";
import fr from "./locales/fr.js";
import ru from "./locales/ru.js";
import es from "./locales/es.js";
import ja from "./locales/ja.js";
import ko from "./locales/ko.js";

export const siteURL = "https://ixiehao.github.io/ClipArray/";
export const currentVersion = "0.2.29";
export const releaseURL = "https://github.com/ixiehao/ClipArray/releases/latest";
export const appLanguageCodes = ["en", "zh-Hans", "fr", "ru", "es", "ja", "ko"];
export const translations = { en, zh, fr, ru, es, ja, ko };
export const languageNames = { en: "English", zh: "简体中文", fr: "Français", ru: "Русский", es: "Español", ja: "日本語", ko: "한국어" };
export const localeURLs = Object.fromEntries(Object.keys(translations).map(language => [language, siteURL + (language === "en" ? "" : language + "/")]));
export const htmlLanguage = language => language === "zh" ? "zh-CN" : language;

// The website and README use the same localized overview card.
export const websiteShareImage = language => siteURL + `assets/share-highlights-${language}.png`;
export const responsiveWebP = (stem, widths, prefix = "") =>
  widths.map(width => `${prefix}${stem}-${width}.webp ${width}w`).join(", ");

export const localizedVisualAssets = Object.fromEntries(Object.entries(translations).map(([language, copy]) => {
  return [language, {
    product: [`assets/workspace-${language}`, copy.productAlt, 804],
    manual: [`assets/manual-${language}`, copy.manualAlt, 828]
  }];
}));
