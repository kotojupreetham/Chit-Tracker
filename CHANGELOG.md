# Changelog

All notable changes to the **Chit-Tracker** project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.0.0] - 2026-05-24

This release represents the initial production-ready release of the **Chit-Tracker** platform, fully restructured, secured, and ready for public display.

### Added
- **Directory Structure Reorganization**: Organized source files into a professional, production-grade layout.
- **Advanced Git Exclusions**: Designed a robust `.gitignore` file that completely secures billing configurations and API keys (`firebase_options.dart`, `google-services.json`).
- **Legal Safeguards**: Established copyleft protections via the GNU Affero General Public License v3.0 (`LICENSE`).
- **Comprehensive Documentation Suite**:
  - Premium `README.md` with responsive visual screenshot assets, installation steps, and system architectures.
  - `CONTRIBUTING.md` detailing formatting commands (`flutter format`) and Git development branching workflows.
  - `SECURITY.md` defining vulnerable disclosure channels and database integrity standards.
  - Initial `CHANGELOG.md` track log.
- **Marketing Audit Reports**: Added strategic scripts, screen blueprints, and distribution guides (`docs/reports/promotion_audit.md`).
- **Strategic Public/Private Separator Guide**: Created safety parameters explaining public exposure limits (`docs/architecture/security_and_anticopy.md`).

### Removed
- **Legacy Files**: Deleted the unused, obsolete `dashboard_stat_card.dart` widget.

---

## [0.5.0] - 2026-05-13
### Added
- Initial development setup of the Chit Manager system.
- Basic Firestore service and real-time StreamBuilders for member widgets.
- PDF generation and native print layout pipelines.
