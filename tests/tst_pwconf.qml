import QtQuick
import QtTest
import "../services/pwconf.js" as P

TestCase {
    name: "PwConf"

    function test_spa() {
        compare(P.spa(450), "450");
        compare(P.spa(0.5), "0.5");
        compare(P.spa(true), "true");
        compare(P.spa("a b"), '"a b"');
        compare(P.spa([]), "[ ]");
        compare(P.spa({ "a.b": 1, "In 1": 2 }), '{\n    a.b = 1\n    "In 1" = 2\n}');
    }
    // every mic effect builds a connected chain: one input, one output, every link between known ports
    function test_micFxGraphs() {
        compare(P.MIC_FX_ORDER.length, Object.keys(P.MIC_FX).length);
        for (const id of P.MIC_FX_ORDER) {
            const g = P.graph(P.MIC_FX[id].steps);
            const names = g.nodes.map(n => n.name);
            verify(g.inputs.length === 1 && g.inputs[0], id + " has an input");
            verify(g.outputs.length === 1 && g.outputs[0], id + " has an output");
            for (const l of g.links.concat(g.inputs.map(i => ({ input: i })), g.outputs.map(o => ({ output: o }))))
                for (const end of [l.input, l.output]) if (end) verify(names.indexOf(end.split(":")[0]) >= 0, id + ": " + end);
        }
    }
    function test_ringAndTremoloUseMult() {
        const robot = P.graph(P.MIC_FX.robot.steps);
        verify(robot.nodes.some(n => n.label === "mult"));
        verify(robot.links.some(l => /:In 2$/.test(l.input)), "the sine goes into the mult's second input");
        const wob = P.graph([{ tremolo: 5, depth: 0.4 }]).nodes;
        const off = wob.find(n => n.label === "linear");
        compare(off.control.Add, 0.8);   // gain swings 0.6 … 1
    }
    function test_micFxConf() {
        const c = P.micFx("microwave", "alsa_input.x");
        verify(c.indexOf('target.object = "alsa_input.x"') >= 0);
        verify(c.indexOf('node.name = "' + P.FX_MIC + '"') >= 0);
        verify(c.indexOf('"Soviet Microwave Mic"') >= 0);
        verify(P.micFx("nope", "x").indexOf('"Potato Mic"') >= 0, "unknown effect falls back to potato");
    }
    function test_shareIsLoopback() {
        const c = P.share();
        verify(c.indexOf("libpipewire-module-loopback") >= 0, "a null sink in context.objects stays inside the child");
        verify(c.indexOf('node.name = "' + P.SHARE_IN + '"') >= 0 && c.indexOf('node.name = "' + P.SHARE_MIC + '"') >= 0);
    }
    function test_eq() {
        compare(P.EQ_FREQS.length, 10);
        for (const id of P.EQ_ORDER) compare(P.EQ_PRESETS[id].gains.length, 10);
        const c = P.eq("alsa_output.y");
        verify(c.indexOf('target.object = "alsa_output.y"') >= 0);
        for (let i = 1; i <= 10; i++) verify(c.indexOf('name = "eq' + i + '"') >= 0);
    }
    function test_preamp() {
        compare(P.preamp([0, 0, 0, 0, 0, 0, 0, 0, 0, 0]), 1);
        fuzzyCompare(P.preamp([-6, 6, 0, 0, 0, 0, 0, 0, 0, 0]), Math.pow(10, -6 / 20), 1e-9);
        compare(P.preamp([-6, -3, 0, 0, 0, 0, 0, 0, 0, 0]), 1);   // cuts need no headroom
    }
    function test_eqParams() {
        const p = P.eqParams(P.EQ_PRESETS.bass.gains);
        verify(p.indexOf('"eq1:Gain" 6') >= 0 && p.indexOf('"eq10:Gain" 0') >= 0 && p.indexOf('"pre:Mult"') >= 0);
    }
    function test_presetOf() {
        compare(P.presetOf(P.EQ_PRESETS.footsteps.gains), "footsteps");
        compare(P.presetOf([1, 0, 0, 0, 0, 0, 0, 0, 0, 0]), "custom");
    }
}
