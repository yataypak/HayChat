# Contributing to HayChat

Thank you for considering a contribution.

## Before you start
- Search existing issues and pull requests before opening a new one.
- For a large feature or architecture change, open an issue first so the approach can be discussed.
- Never include real user data, credentials, API keys, signing keys, tokens, or private messages in issues, tests, screenshots, or commits.

## Development setup
1. Install the current stable Flutter SDK.
2. Run `flutter pub get`.
3. Run `dart format .`.
4. Run `flutter analyze`.
5. Run `flutter test`.
6. For Android, run `flutter build apk --debug` (and a release build when release-related code changes).

## Pull request expectations
- Keep each pull request focused and explain the user-visible change.
- Include or update tests for changed behavior.
- Describe manual test steps and supported Android versions/devices where relevant.
- Document new permissions, network calls, storage behavior, cryptographic changes, and backend/API changes.
- Do not claim a feature is production-ready when it is a mock, placeholder, or unverified integration.
- Do not commit generated build output or local machine configuration.

## Dependency and asset policy
- Explain why each new package, SDK, font, image, or other external asset is needed.
- Check its exact license and version before adding it.
- Preserve copyright, attribution, license and NOTICE requirements.
- Avoid unmaintained packages and do not implement cryptographic protocols from scratch.
- Include dependency/license changes in the pull request description. Add or update an SBOM/license report as the release process matures.

## License for contributions
By submitting a contribution, you agree that it is provided under the Apache License 2.0, consistent with the project license, unless a separate written agreement says otherwise. Submit only material you have the right to contribute.
