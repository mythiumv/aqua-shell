# Task 1 report: Style defaults and normalization

Built `modules/lock/face/style.js` (.pragma library, no imports): DEFAULTS, normalize(raw), set(raw, path, value). Added Config keys lockStyle, loginSameWallpaper, loginWallpaper, weatherCity, weatherLat, weatherLon after lockBeforeSleep. motionTable is not part of Task 1 and was not added.

RED: `QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 /usr/lib/qt6/bin/qmltestrunner -input tests/tst_lockstyle.qml` -> FAIL "style.js unavailable".
GREEN: same command -> 7 passed, 0 failed (4 specified tests plus test_validHexAccepted).

Files: modules/lock/face/style.js, tests/tst_lockstyle.qml, config/Config.qml.
Concerns: ranges for clock.weight (100-900) and loginIdleSec (0-3600) were not given in constraints; chosen by me. Non-string/invalid fontt, dateFormat, greeting fall back to defaults.
