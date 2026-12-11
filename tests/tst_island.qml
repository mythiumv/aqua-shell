import QtQuick
import QtTest
import "../services/island.js" as I

TestCase {
    name: "Island"
    function test_timerForms() {
        compare(I.parseTimer("timer 10m"), 600);
        compare(I.parseTimer("timer 10 min"), 600);
        compare(I.parseTimer("10 min timer"), 600);
        compare(I.parseTimer("10m timer"), 600);
        compare(I.parseTimer("Timer 1h30m"), 5400);
        compare(I.parseTimer("timer 90s"), 90);
        compare(I.parseTimer("timer 1:30"), 90);
        compare(I.parseTimer("timer 5"), 300);
        compare(I.parseTimer("timer 2 hours"), 7200);
        compare(I.parseTimer("  timer 45 sec  "), 45);
    }
    function test_timerRejects() {
        compare(I.parseTimer("timer"), null);
        compare(I.parseTimer("10 timers"), null);
        compare(I.parseTimer("timer 0"), null);
        compare(I.parseTimer("timer 25h"), null);
        compare(I.parseTimer("firefox"), null);
        compare(I.parseTimer("timer 1:99"), null);
    }
    function test_fmt() {
        compare(I.fmtTimer(599.2), "10:00");
        compare(I.fmtTimer(59), "0:59");
        compare(I.fmtTimer(3723), "1:02:03");
        compare(I.fmtTimer(-4), "0:00");
    }
    function test_human() {
        compare(I.humanTimer(600), "10 min"); compare(I.humanTimer(5400), "1 h 30 min");
        compare(I.humanTimer(90), "1 min 30 s"); compare(I.humanTimer(45), "45 s"); compare(I.humanTimer(7200), "2 h");
    }
    function test_micApps() {
        const sources = [{ index: 54, name: "alsa_output.x.monitor" }, { index: 55, name: "alsa_input.x" }];
        const outs = [{ source: 55, properties: { "application.name": "equibop" } },
                      { source: 54, properties: { "application.name": "cava" } },
                      { source: 55, properties: { "application.name": "equibop" } },
                      { source: 55, properties: {} }];
        compare(I.micApps(outs, sources), ["equibop", "An app"]);
        compare(I.micApps([], sources), []);
        compare(I.micApps([{ source: 55, corked: true, properties: { "application.name": "obs" } }], sources), []);
        compare(I.micApps(null, null), []);
    }
}
