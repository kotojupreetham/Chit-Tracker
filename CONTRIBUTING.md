# Contributing to Chit-Tracker

Thank you for your interest in contributing to **Chit-Tracker**! By contributing, you help make this monthly chit-group ledger management platform more stable, secure, and modern.

Please take a moment to review the following guidelines before you start writing code.

---

## ⚖️ License & Legal Agreements
By contributing to this repository, you agree that your contributions will be licensed under its **GNU Affero General Public License v3.0 (AGPL-3.0)**. 

---

## 🛠️ Code of Conduct & Integrity
* Maintain professional behavior in all communication (issues, discussions, PRs).
* Respect the security policies: **never commit keys, passwords, local JSON dumps, or credentials** to the public repository.

---

## 💻 Workflow & Branching
We follow a standard Git-flow branch organization:

1. **`master` / `main`**: Production-ready branch. Do not push directly here.
2. **`develop`**: Unstable development branch where all features are merged before release.
3. **`feature/your-feature-name`**: Create a specific feature branch off `develop` for your changes.

### Step-by-Step Contribution:
1. Fork the repository.
2. Clone your fork locally.
3. Create a branch for your feature:
   ```bash
   git checkout -b feature/amazing-feature
   ```
4. Commit your changes in small, logical steps:
   ```bash
   git commit -m "feat: integrate biometrics for login screen"
   ```
5. Push to your feature branch:
   ```bash
   git push origin feature/amazing-feature
   ```
6. Open a Pull Request against the parent `develop` branch.

---

## 🎨 Styling & Code Quality Rules

We adhere strictly to official Dart styling conventions:
* **Formatting**: Always format your files before staging. Run:
  ```bash
  flutter format lib/
  ```
* **Lints**: Check that the code is free of warnings and issues. Clean compilation is required:
  ```bash
  flutter analyze
  ```
* **Decoupling**: Keep UI separate from business logic. Always wrap platform calls in descriptive Service classes (e.g., inside `lib/services/`).

---

## 🧪 Testing
If your change modifies core ledger models or accounting logic (e.g., dividend equations inside `lib/models/` or service actions):
* Write or update appropriate tests in the `test/` directory.
* Run the tests to ensure no regressions occur:
  ```bash
  flutter test
  ```
