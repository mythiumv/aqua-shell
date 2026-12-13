import importlib.util
import os
import unittest

spec = importlib.util.spec_from_file_location("audio_share", os.path.join(os.path.dirname(__file__), "..", "services", "audio-share.py"))
share = importlib.util.module_from_spec(spec)
spec.loader.exec_module(share)


def node(i, **p):
    return {"id": i, "type": "PipeWire:Interface:Node", "info": {"props": p}}


def port(i, nid, direction, ch, monitor=False):
    p = {"node.id": nid, "audio.channel": ch}
    if monitor:
        p["port.monitor"] = True
    return {"id": i, "type": "PipeWire:Interface:Port", "info": {"direction": direction, "props": p}}


def link(i, out_port, in_port, in_node):
    return {"id": i, "type": "PipeWire:Interface:Link", "info": {"output-port-id": out_port, "input-port-id": in_port, "input-node-id": in_node}}


MIX = [node(1, **{"node.name": "aqua_mic_in", "media.class": "Audio/Sink"}), port(11, 1, "input", "FL"), port(12, 1, "input", "FR"),
       port(13, 1, "output", "FL", monitor=True)]
MIC = [node(2, **{"node.name": "mic", "media.class": "Audio/Source"}), port(21, 2, "output", "FL"), port(22, 2, "output", "FR")]
FIREFOX = [node(3, **{"node.name": "Firefox", "media.class": "Stream/Output/Audio", "application.process.binary": "firefox"}),
           port(31, 3, "output", "FL"), port(32, 3, "output", "FR")]
CALL = [node(4, **{"node.name": "equibop", "media.class": "Stream/Output/Audio", "application.process.binary": "equibop"}),
        port(41, 4, "output", "FL"), port(42, 4, "output", "FR")]
FX = [node(5, **{"node.name": "aqua_fx_mic", "media.class": "Audio/Source"}), port(51, 5, "output", "MONO")]


class Plan(unittest.TestCase):
    def test_links_mic_and_chosen_apps_only(self):
        add, remove = share.plan(MIX + MIC + FIREFOX + CALL, "mic", {"firefox"})
        self.assertEqual(add, [(21, 11), (22, 12), (31, 11), (32, 12)])
        self.assertEqual(remove, [])

    def test_mono_effect_feeds_both_sides(self):
        add, _ = share.plan(MIX + FX, "aqua_fx_mic", set())
        self.assertEqual(add, [(51, 11), (51, 12)])

    def test_idempotent_and_unlinks_what_is_no_longer_wanted(self):
        objs = MIX + MIC + FIREFOX + [link(90, 21, 11, 1), link(91, 22, 12, 1), link(92, 31, 11, 1), link(93, 32, 12, 1)]
        self.assertEqual(share.plan(objs, "mic", {"firefox"}), ([], []))
        self.assertEqual(share.plan(objs, "mic", set()), ([], [92, 93]))

    def test_no_mix_node_no_work(self):
        self.assertEqual(share.plan(MIC + FIREFOX, "mic", {"firefox"}), ([], []))


if __name__ == "__main__":
    unittest.main()
