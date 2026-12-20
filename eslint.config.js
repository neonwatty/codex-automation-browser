import js from "@eslint/js";
import globals from "globals";
export default [
  { ignores: ["dist/**", "coverage/**", "**/.build/**", "**/.swiftpm/**"] },
  js.configs.recommended,
  {
    files: ["**/*.js"],
    ignores: ["client/**"],
    languageOptions: { globals: globals.nodeBuiltin },
  },
  { files: ["client/**/*.js"], languageOptions: { globals: globals.browser } },
  {
    rules: {
      "max-lines": ["error", 300],
      "max-lines-per-function": ["error", { max: 60 }],
      "prefer-const": "error",
      "no-var": "error",
      "no-eval": "error",
    },
  },
];
