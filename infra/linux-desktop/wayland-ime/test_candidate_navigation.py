import copy
import json
from pathlib import Path
import re
import tempfile
import unittest
from unittest.mock import patch
from PIL import Image, ImageDraw

import candidate_navigation as c


class NavigationTests(unittest.TestCase):
    def setUp(self):
        parent = tempfile.TemporaryDirectory()
        self.addCleanup(parent.cleanup)
        self.root = Path(parent.name)
        self.base = {'kana-preedit': {'presentation': 8,'epoch':1,'committed':'hello'},
                     'conversion': {'presentation':11},
                     'committed': {'presentation':12,'committed':'日本','commits':1}}
        self.points = []
        self.events = []
        for i, ((step,key), preview) in enumerate(zip(c.STEPS, ['日本','にほん','日本']), 9):
            p = {'presentation':i,'committed':'hello','epoch':1,'preview':preview,'commits':0,'composing':True}
            f = f'candidate-{step}-readiness-1.png'
            sha = self.png(f, i)
            self.points.append({'step':step,'observer':p,'pixels':{'file':f,'sha256':sha},'frame':{'ready':True,'presentation':i}})
            self.events.extend([dict(stage='conversion',keysym=key,down=True),
                dict(stage='conversion',keysym=key,down=False),
                dict(stage='candidate-navigation',type='frame',step=step,presentation=i,sha256=sha)])
        self.events.extend(dict(stage='commit',keysym='Return',down=b) for b in (True,False))
        self.log = 'zwp_text_input_v1#1.commit_string(6, "日本")\n'
        self.report = {'native_executed':True,'gpui_ime_verified':True,'status':'passed',
                       'cleanup':{'verified':True},'focus_click':{'field':[100,100,600,146]},
                       'checkpoints':[{'stage':'committed','pixels':{
                           'file':'committed.png','sha256':self.png('committed.png',0)}}],
                       'candidate_navigation':self.points}
    def png(self, name, index):
        image=Image.new('RGB',(960,640))
        if index:
            ImageDraw.Draw(image).rectangle((index*35,220,index*35+24,244),fill=(230,230,230))
        p=self.root/name
        image.save(p)
        return c.gpui.sha(p)
    def run_gate(self):
        r=self.root
        (r/'events.jsonl').write_text('\n'.join(map(json.dumps,self.events)))
        (r/'gpui-snapshot.log').write_text(self.log)
        self.report['evidence_inputs']={f:c.gpui.sha(r/f) for f in ('events.jsonl','gpui-snapshot.log')}
        (r/'result.json').write_text(json.dumps(self.report))
        with patch.object(c.gpui,'presented_states',return_value=[p['observer'] for p in self.points]), \
             patch.object(c.gpui,'validate_checkpoints',return_value=self.base), \
             patch.object(c.gpui,'presentation_frame_ready',side_effect=lambda s,i:{'ready':True,'presentation':i}):
            return c.verify(r)
    def reject(self, phrase):
        with self.assertRaisesRegex(c.gpui.evidence.EvidenceError,re.escape(phrase)):
            self.run_gate()
    def test_complete_synthetic_data_is_not_visual_acceptance(self):
        d=self.run_gate()
        self.assertEqual(d['status'],'ready-for-manual-visual-review')
        self.assertIs(d['candidate_table_verified'],False)
    def test_legacy(self):
        self.report.pop('candidate_navigation'); self.reject('legacy evidence')
    def test_wrong_order(self):
        self.events[4],self.events[5]=self.events[5],self.events[4]
        self.reject('not captured between')
    def test_same_candidate(self):
        self.points[1]['observer']['preview']='日本'
        self.reject('Up did not change')
    def test_bad_frame(self):
        self.points[1]['frame']['ready']=False; self.reject('not a native presented callback')
    def test_changed_png(self):
        self.png(self.points[1]['pixels']['file'],7); self.reject('captured candidate image drift')
    def test_no_popup(self):
        p=self.points[2]['pixels']; p['sha256']=self.png(p['file'],0)
        self.events[8]['sha256']=p['sha256']
        self.reject('popup or changed highlight pixels absent')
    def test_extra_commit(self):
        self.log += self.log; self.reject('native Wayland commit differs')
    def test_wrong_owner(self):
        self.points[1]['observer']['epoch']=4; self.reject('composition changed owner')


if __name__=='__main__':
    unittest.main()
