# 🪙 Chit-Tracker

[![Flutter Version](https://img.shields.io/badge/Flutter-^3.10.8-02569B?logo=flutter&logoColor=white&style=flat-square)](https://flutter.dev)
[![Firebase Cloud Sync](https://img.shields.io/badge/Firebase-Firestore-FFCA28?logo=firebase&logoColor=black&style=flat-square)](https://firebase.google.com)
[![License](https://img.shields.io/badge/License-GNU%20AGPLv3-red?style=flat-square)](LICENSE)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=flat-square)](CONTRIBUTING.md)
[![Platform](https://img.shields.io/badge/Platform-Android%20%7C%20iOS%20%7C%20Web-blue?style=flat-square)](#)

A high-performance, premium, offline-first mobile and cross-platform application designed to manage monthly **Chit Fund groups**, members, dividend allocations, and payments seamlessly. Built with Flutter, this system blends near-zero latency local storage with secure real-time Firestore synchronization.

---

## 🌟 Visual Preview

> [!NOTE]
> Below are high-fidelity captures showing the state-of-the-art Material 3 user interface in action.

| **Dashboard Analytics** | **Members & PDF Export** |
|:---:|:---:|
| ![Dashboard Overview](assets/images/ss_dashboard.jpeg) | ![Members Listing](assets/images/ss_members_list.jpeg) |

| **Add Member UI** | **Receipt Processing** |
|:---:|:---:|
| ![Add Member Dialog](assets/images/ss_add_member_dialog.jpeg) | ![Payment Verification](assets/images/ss_payment_history.jpeg) |

---

## 🚀 Key Features

* **⚡ Modern Responsive UI**: Gorgeous Material 3 implementation employing cohesive palettes, HSL tailoring, glassmorphic accents, and smooth 250ms interactive micro-animations.
* **📦 Offline-First Ledger**: A hyper-robust local storage engine allowing instant reads and writes without internet latency, keeping financial operations fully active offline.
* **☁️ Optional Cloud Sync**: Background cloud sync that replicates transactions, member cards, and cycles to Google Firestore securely when online, while keeping local binary data on-device.
* **📑 One-Click PDF Reporting**: High-precision PDF document generation with print/share layout system integration for immediate professional invoice and receipt exports.
* **🏷️ Interactive Payment Tracking**: Multi-state toggle chips representing monthly payment statuses (Paid vs. Pending) with real-time reactive aggregations of pending balances.
* **🔒 Professional Security Foundations**: Ready for Firebase App Check and granular server-side validation rules to block malicious connection requests and API abuse.

---

## 🛠️ Technology Stack

* **Core Framework**: [Flutter SDK](https://flutter.dev) (Dart language) — Multi-platform compiled native performance.
* **Local Storage**: `path_provider` + Custom JSON transaction journaling system (for offline-first capability).
* **Database & Cloud Sync**: [Google Cloud Firestore](https://firebase.google.com/products/firestore) — Real-time reactive data streaming.
* **Typography**: `google_fonts` (Poppins text styles) for modern, clean typography.
* **Document Generation**: `pdf` + `printing` for native cross-platform layout exports.
* **Media Handling**: `image_picker` for processing proof files and receipts on-device.

---

## 📐 Architecture Overview

Chit-Tracker adheres to clean, decoupled software engineering patterns:

```
                  ┌───────────────────────────────┐
                  │          Flutter UI           │
                  │  (Screens, Custom Widgets)    │
                  └───────────────┬───────────────┘
                                  │
                                  ▼
                  ┌───────────────────────────────┐
                  │       State Management        │
                  │  (Streams & Reactive Builders)│
                  └───────────────┬───────────────┘
                                  │
                                  ▼
                  ┌───────────────────────────────┐
                  │        Services Layer         │
                  │ (Auth, Ledger, PDF, Storage)  │
                  └───────┬───────────────┬───────┘
                          │               │
            (Offline Read/Write)     (Online Sync)
                          ▼               ▼
          ┌───────────────────┐       ┌───────────────────┐
          │   Local Storage   │       │  Cloud Firestore  │
          │   (JSON Ledger)   │       │  (Real-time Sync) │
          └───────────────────┘       └───────────────────┘
```

* **Models Layer**: Strict static schemas (`Member`, `Payment`, `ChitGroup`, `MonthlyCycle`) that validate inputs before storage.
* **Services Layer**: Clean single-responsibility classes. `SyncService` coordinates conflicts, `LedgerService` controls balance accounts, and `ExportService` parses documents.
* **Widgets Layer**: Decoupled visual modules (e.g., `MemberCard`) utilizing animated containers for layout-level status transitions.

---

## 📂 Project Directory Structure

```
Project Root/
│
├── assets/                    # Static UI Resources
│   ├── images/                # High-fidelity Screenshots & Mockups
│   ├── videos/                # Promotional Walkthroughs & Teasers
│   └── icons/                 # Brand Logos & Visual Vectors
│
├── docs/                      # Architectural & Audit Documentation
│   ├── architecture/          # Security specifications & system structures
│   ├── reports/               # Promotional audits & scripts
│   └── diagrams/              # Mermaid layout graphs
│
├── lib/                       # Primary Source Code
│   ├── main.dart              # Application Entry Point
│   ├── animations/            # Slide-and-fade page routing mechanics
│   ├── models/                # Static data structures & maps
│   ├── screens/               # User interface layouts (Dashboard, Groups, Login)
│   ├── services/              # APIs, Sync, and PDF Engines
│   ├── utils/                 # Theme styling and formatter modules
│   └── widgets/               # Reusable UI component modules
│
├── test/                      # Unit & Widget Verification Tests
├── scripts/                   # Utility automation & DB seeding tools
│
├── LICENSE                    # Affero GPLv3 Legal Framework
├── CONTRIBUTING.md            # Guidelines for Developer Pull Requests
├── SECURITY.md                # Vulnerability disclosure policies
├── CHANGELOG.md               # Version iteration track log
├── pubspec.yaml               # Flutter package configuration dependencies
└── .gitignore                 # Secure credential filter configurations
```

---

## ⚙️ Installation & Setup Guide

### Prerequisites
* [Flutter SDK](https://docs.flutter.dev/get-started/install) installed (Version `^3.10.8`).
* [Android Studio](https://developer.android.com/studio) / [VS Code](https://code.visualstudio.com/) configured with Dart extensions.
* Firebase account for cloud sync setups.

### Step 1: Clone and Enter the Directory
```bash
git clone https://github.com/kotojupreetham/Chit-Tracker.git
cd Chit-Tracker
```

### Step 2: Fetch System Dependencies
```bash
flutter pub get
```

### Step 3: Configure Firebase Sync (Optional)
If you wish to enable the optional real-time Cloud Sync features:
1. Initialize a new project on your [Firebase Console](https://console.firebase.google.com/).
2. Run the FlutterFire CLI in your terminal:
   ```bash
   flutterfire configure
   ```
3. This generates your platform configurations which are safely excluded in your `.gitignore` to protect your database billing keys.

### Step 4: Launch the Application
Connect a mobile emulator or physical device, and run:
```bash
flutter run
```

---

## 🗺️ Roadmap & Future Vision

* [ ] **Biometric Login**: Lock financial information behind native TouchID/FaceID interfaces.
* [ ] **Intelligent Dividend Engine**: Automate member dividend shares and bidding calculations via secure Cloud Functions.
* [ ] **Automated Reminders**: Direct WhatsApp API and SMS integrations for members with pending accounts.
* [ ] **Cross-Platform Analytics**: Dedicated reporting dashboards optimized for desktop and tablet screens.

---

## 🤝 Contributing

Contributions are welcome! Please read [CONTRIBUTING.md](CONTRIBUTING.md) to review coding standards, branching structures, and PR rules.

---

## 📄 License

This project is licensed under the terms of the **GNU Affero General Public License v3.0 (AGPL-3.0)**. Anyone wishing to host public copies of this code as a network service must publish all backend modifications. See the [LICENSE](LICENSE) file for details.

---

## 📬 Contact & Support

* **Project Founder**: K. Preetham — [GitHub Profile](https://github.com/kotojupreetham)
* **Email Support**: support@chit-tracker.com
* **Issue Submissions**: [Chit-Tracker Github Issues](https://github.com/kotojupreetham/Chit-Tracker/issues)
