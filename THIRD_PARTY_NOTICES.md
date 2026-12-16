# Third-party notices

MingDisk itself is licensed under the MIT License (see `LICENSE`). The following third-party work is included or adapted.

## trash-core / trash-forensic

- Project: [SecurityRonin/trash-forensic](https://github.com/SecurityRonin/trash-forensic), crate `trash-core`
- Author: Albert Hui <albert@securityronin.com>
- License: Apache License 2.0 (see `LICENSE-APACHE`)

`Sources/MingPanCore/DsStore.swift` is a Swift adaptation of the macOS Trash `.DS_Store` put-back parser (`ptbN` / `ptbL`) from `trash-core` (`src/macos.rs`). The test fixture `Tests/MingPanCoreTests/Fixtures/putback.DS_Store` is copied from the same project's test data.

The adapted parser is used only to read Finder put-back metadata for the Trash manager. It does not modify `.DS_Store` or the Trash.
