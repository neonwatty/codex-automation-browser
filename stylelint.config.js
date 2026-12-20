export default {
  ignoreFiles: ["**/.build/**", "dist/**"],
  extends: ["stylelint-config-standard"],
  rules: {
    // Selectors with the same final element often belong to unrelated components.
    "no-descending-specificity": null,
    "selector-class-pattern": "^[a-zA-Z][a-zA-Z0-9-]*$",
    "selector-id-pattern": "^[a-zA-Z][a-zA-Z0-9-]*$",
  },
};
