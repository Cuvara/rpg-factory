#!/usr/bin/env bash
# VFX schema, quality plugin, adapter and workflow coverage.
set -euo pipefail
. "$(dirname "${BASH_SOURCE[0]}")/../scripts/lib/compat.sh"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp_win)" || exit 1
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/authoring/vfx/specs" "$T/unity/Assets"
python3 -B - "$ROOT" "$T" <<'PY'
import importlib.util,json,pathlib,re,sys
root=pathlib.Path(sys.argv[1]); temp=pathlib.Path(sys.argv[2]); sys.path.insert(0,str(root/'scripts/checks'))
from domains._api import Context
plugin_spec=importlib.util.spec_from_file_location('vfx_quality',root/'scripts/checks/domains/vfx.py'); plugin=importlib.util.module_from_spec(plugin_spec); plugin_spec.loader.exec_module(plugin)
registry=json.loads((root/'registry.json').read_text())
for path in sorted((root/'templates/vfx').glob('*.md')):
 data=json.loads(re.search(r'^---json\s*\n(.*?)\n---',path.read_text(),re.S).group(1)); assert data['status']=='draft'; assert data['schema_version']==2
 (temp/'authoring/vfx/specs'/(path.stem+'.artifact.json')).write_text(json.dumps(data))
assert len(list((root/'templates/vfx').glob('*.md')))==4
design={'id':'DS-event-001','kind':'feature-spec','domain':'design','spec':{'gameplay_events':['combat.hit']}}
valid={'id':'VFX-burst-001','kind':'vfx-spec','domain':'vfx','status':'approved','spec':{'purpose':'proposal','triggers':['DS-event-001'],'duration_seconds':1,'phases':[{'name':'active','duration_seconds':1}],'curves':[{'property':'size','keyframes':[{'time':0,'value':0},{'time':1,'value':1}]}],'particle_systems':[{'id':'main','max_particles':8,'lifetime_seconds':1,'spawn_per_second':8}],'materials':[],'platforms':{'desktop':{'budget':{'max_particles':10,'max_overdraw':1,'max_draw_calls':1,'max_ms':1},'constraints':[]}},'platform_constraints':[],'dependencies':[{'id':'UI-cue-001','kind':'ui','status':'tbd'}]}}
ctx=Context(str(temp/'authoring'),registry,'',{'DS-event-001':('design/features/event.json',design),'VFX-burst-001':('vfx/specs/spec.json',valid)},lambda _:None)
def states(a): return {r.check:r.state for r in plugin.check(a,ctx)}
assert all(x=='PASS' for x in states(valid).values()),states(valid)
cases=[]
bad=json.loads(json.dumps(valid)); bad['spec']['triggers']=['missing']; cases.append(('trigger',bad,'vfx-triggers'))
bad=json.loads(json.dumps(valid)); bad['spec']['phases'][0]['duration_seconds']=-1; cases.append(('negative phase',bad,'vfx-timing'))
bad=json.loads(json.dumps(valid)); bad['spec']['phases'][0]['duration_seconds']=0.5; cases.append(('phase sum',bad,'vfx-timing'))
bad=json.loads(json.dumps(valid)); bad['spec']['curves'][0]['keyframes'].reverse(); cases.append(('unsorted curve',bad,'vfx-curves'))
bad=json.loads(json.dumps(valid)); bad['spec']['curves'][0]['keyframes'][0]['time']=2; cases.append(('curve range',bad,'vfx-curves'))
bad=json.loads(json.dumps(valid)); bad['spec']['platforms']['desktop']['budget']['max_particles']=2; cases.append(('particle maximum',bad,'vfx-platform-budgets'))
bad=json.loads(json.dumps(valid)); bad['spec']['dependencies']=[{'id':'missing-ui','kind':'ui','status':'required'}]; cases.append(('sync dependency',bad,'vfx-sync-dependencies'))
bad=json.loads(json.dumps(valid)); bad['kind']='vfx-asset'; bad['sources']=['VFX-burst-001']; bad['spec']={'asset_path':'Assets/VFX/a.prefab','stats':{}}; cases.append(('missing asset stats',bad,'vfx-asset-budget'))
bad=json.loads(json.dumps(valid)); bad['kind']='vfx-asset'; bad['sources']=['VFX-burst-001']; bad['spec']={'asset_path':'Assets/VFX/a.prefab','stats':{'mobile':{'particles':1,'overdraw':0.1,'draw_calls':1,'ms':0.1}}}; cases.append(('missing expected platform stats',bad,'vfx-asset-budget'))
for name,artifact,check in cases: assert states(artifact)[check]=='FAIL',(name,states(artifact))
# Numeric budgets, particle maxima and measurements must reject NaN, infinity and negatives.
numeric_failures=[]
for key,value in [('max_particles',float('nan')),('max_overdraw',float('inf')),('max_draw_calls',-1),('max_ms',float('nan'))]:
    bad=json.loads(json.dumps(valid)); bad['spec']['platforms']['desktop']['budget'][key]=value
    try:
        if states(bad)['vfx-platform-budgets']!='FAIL': numeric_failures.append('invalid budget '+key)
    except Exception: numeric_failures.append('invalid budget '+key+' crashed')
for value in (float('nan'),float('inf'),-1):
    bad=json.loads(json.dumps(valid)); bad['spec']['particle_systems'][0]['max_particles']=value
    try:
        if states(bad)['vfx-platform-budgets']!='FAIL': numeric_failures.append('invalid particle maximum '+str(value))
    except Exception: numeric_failures.append('invalid particle maximum '+str(value)+' crashed')
for label,mutate in [('non-finite phase',lambda a:a['spec']['phases'][0].update(duration_seconds=float('nan'))),('non-finite curve',lambda a:a['spec']['curves'][0]['keyframes'][0].update(value=float('inf')))]:
    bad=json.loads(json.dumps(valid)); mutate(bad)
    try:
        check='vfx-timing' if label.endswith('phase') else 'vfx-curves'
        if states(bad)[check]!='FAIL': numeric_failures.append(label)
    except Exception: numeric_failures.append(label+' crashed')
source=valid
ctx.artifacts['VFX-burst-001']=('vfx/specs/spec.json',source)
for stat,value in [('particles',float('nan')),('overdraw',float('inf')),('draw_calls',-1),('ms',float('nan'))]:
    bad={'id':'VFX-stat-test','kind':'vfx-asset','domain':'vfx','sources':['VFX-burst-001'],'spec':{'asset_path':'Assets/VFX/a.prefab','stats':{'desktop':{'particles':1,'overdraw':0.1,'draw_calls':1,'ms':0.1}}}}
    bad['spec']['stats']['desktop'][stat]=value
    try:
        if states(bad)['vfx-asset-budget']!='FAIL': numeric_failures.append('invalid stat '+stat)
    except Exception: numeric_failures.append('invalid stat '+stat+' crashed')
adapter_spec=importlib.util.spec_from_file_location('unity_vfx',root/'scripts/adapters/vfx/unity.py'); adapter=importlib.util.module_from_spec(adapter_spec); adapter_spec.loader.exec_module(adapter)
prefab=temp/'unity/Assets/test.prefab'; prefab.write_text('ParticleSystem:\n  maxNumParticles: 2\n')
for value in (float('nan'),float('inf'),-1,2.5):
    try:
        result=adapter.inspect(temp/'unity','Assets/test.prefab',budget={'max_particles':value})
        if result['state']!='FAIL' or result['comparisons']: numeric_failures.append('Unity invalid numeric budget '+str(value))
    except Exception: numeric_failures.append('Unity invalid numeric budget '+str(value)+' crashed')
if numeric_failures: print('FAIL '+', '.join(numeric_failures),file=sys.stderr)
assert not numeric_failures, 'invalid numeric budgets or stats were accepted'
orig_events=list(ctx.registry['domains']['vfx']['engineering_event_ids'])
ctx.registry['domains']['vfx']['engineering_event_ids']=['EVT-combat-hit']
event_spec=json.loads(json.dumps(valid)); event_spec['spec']['triggers']=['EVT-combat-hit']; assert states(event_spec)['vfx-triggers']=='PASS'
ctx.registry['domains']['vfx']['engineering_event_ids']=orig_events
gameplay_spec=json.loads(json.dumps(valid)); gameplay_spec['spec']['triggers']=['GAME_EVENT_TYPE_ABILITY_CAST']; assert states(gameplay_spec)['vfx-triggers']=='PASS'
unknown_event_spec=json.loads(json.dumps(valid)); unknown_event_spec['spec']['triggers']=['GAME_EVENT_TYPE_NOT_REAL']; assert states(unknown_event_spec)['vfx-triggers']=='FAIL'
ctx.artifacts['UI-cue-001']=('ui/specs/cue.json',{'domain':'ui'})
sync_spec=json.loads(json.dumps(valid)); sync_spec['spec']['dependencies']=[{'id':'UI-cue-001','kind':'ui','status':'required'}]; assert states(sync_spec)['vfx-sync-dependencies']=='PASS'
graph=json.loads(json.dumps(valid)); graph['kind']='vfx-asset'; graph['spec']={'asset_path':'Assets/VFX/burst.vfx','stats':{}}
assert states(graph)['vfx-graph-visual-verification']=='HUMAN_REQUIRED'
asset={'id':'VFX-asset-001','kind':'vfx-asset','domain':'vfx','sources':['VFX-burst-001'],'spec':{'stats':{'desktop':{'particles':11,'overdraw':0.5,'draw_calls':1,'ms':0.5}},'asset_path':'Assets/VFX/a.prefab'}}
ctx.artifacts['VFX-asset-001']=('vfx/assets/a.asset.json',asset)
assert states(asset)['vfx-asset-budget']=='FAIL'
verified=json.loads(json.dumps(valid)); verified['status']='verified'; assert states(verified)['vfx-verification-evidence']=='FAIL'
asset['status']='verified'; asset['spec']['checks']=['prefab-inspection']; assert states(verified)['vfx-verification-evidence']=='PASS'
print('VFX domain failure cases: %d passed, 0 failed' % len(cases))
PY
# Style profile and production evidence checks, on a work copy of the vfx-production "done" fixture
# (authoring repo + effect project with its capture and the vfx_style.py lint result next to it).
cp -r "$ROOT/tests/fixtures/vfx/plan/done" "$T/st"
python3 -B - "$ROOT" "$T/st" <<'PY'
import hashlib,importlib.util,json,os,pathlib,re,sys
root=pathlib.Path(sys.argv[1]); st=pathlib.Path(sys.argv[2]); sys.path.insert(0,str(root/'scripts/checks'))
from domains._api import Context
ps=importlib.util.spec_from_file_location('vfx_quality_style',root/'scripts/checks/domains/vfx.py'); plugin=importlib.util.module_from_spec(ps); ps.loader.exec_module(plugin)
registry=json.loads((root/'registry.json').read_text(encoding='utf-8'))
auth=st/'authoring'; project=st/'project'; cap=project/'Captures/FireBolt/seed-1234-gameplay-dusk'
FRONT=re.compile(r'\A---json\s*\n(.*?)\n---',re.S)
def load(p): return json.loads(FRONT.match(p.read_text(encoding='utf-8')).group(1))
def dump(p,obj): p.parent.mkdir(parents=True,exist_ok=True); p.write_text('---json\n'+json.dumps(obj,indent=1)+'\n---\n',encoding='utf-8',newline='\n')
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def blob(p): d=p.read_bytes(); return hashlib.sha1(b'blob %d\x00'%len(d)+d).hexdigest()
def clone(x): return json.loads(json.dumps(x))
base={}
for p in sorted(auth.rglob('*.md')):
    if p.read_text(encoding='utf-8').startswith('---json'): o=load(p); base[o['id']]=(p.relative_to(auth).as_posix(),o)
style_rel,style=base['VFX-style-001']; spec_rel,fspec=base['VFX-spec-001']; asset_rel,fasset=base['VFX-asset-001']
VERIFIED={'state':'verified','reasons':['test double']}
def ctx_for(extra=(),drop=(),approval=VERIFIED,roots=True):
    arts={k:v for k,v in base.items() if k not in drop}
    for rel,obj in extra: arts[obj['id']]=(rel,obj)
    c=Context(str(auth),registry,'',arts,lambda _:None,{'authoring':auth,'unityvfx':project} if roots else {})
    c.approval=lambda _aid:approval
    return c
def state(a,check,c=None):
    rows={r.check:r for r in plugin.check(a,c or ctx_for())}
    return rows[check].state if check in rows else None
def reasons(a,check,c=None): return [x for r in plugin.check(a,c or ctx_for()) if r.check==check for x in r.reasons]
n=0
def expect(label,got,want):
    global n
    assert got==want,(label,got,want); n+=1
# vfx-style: the kind is graded (no vfx-kind FAIL) and the profile resolves with vfx_style.py.
expect('style profile',{r.check:r.state for r in plugin.check(style,ctx_for())},{'vfx-style-profile':'PASS'})
bad=clone(style); bad['binding_values']=False; expect('style not binding',state(bad,'vfx-style-profile'),'FAIL')
bad=clone(style); bad['id']='VFX-style-002'; del bad['spec']['palette']; dump(auth/'vfx/style/broken.md',bad)
expect('style malformed',state(bad,'vfx-style-profile',ctx_for([('vfx/style/broken.md',bad)],drop=['VFX-style-001'])),'FAIL')
assert any('palette' in x for x in reasons(bad,'vfx-style-profile',ctx_for([('vfx/style/broken.md',bad)],drop=['VFX-style-001'])))
second=clone(style); second['id']='VFX-style-003'; dump(auth/'vfx/style/second.md',second)
expect('two live profiles',state(style,'vfx-style-profile',ctx_for([('vfx/style/second.md',second)])),'FAIL')
second['status']='superseded'; expect('superseded profile',state(style,'vfx-style-profile',ctx_for([('vfx/style/second.md',second)])),'PASS')
(auth/'vfx/style/broken.md').unlink(); (auth/'vfx/style/second.md').unlink()
# vfx-spec-style: a spec naming the profile keeps its budgets and phase shares inside the profile's bands.
sspec=clone(fspec); sspec['id']='VFX-spec-style'
sspec['spec'].update(style='VFX-style-001',triggers=[],curves=[],materials=[],dependencies=[],platform_constraints=[],
    particle_systems=[{'id':'bolt','max_particles':300,'lifetime_seconds':1,'spawn_per_second':300}],
    platforms={'android':{'budget':{'max_particles':500,'max_overdraw':1,'max_draw_calls':2,'max_ms':0.5},'constraints':[]}})
expect('spec style',state(sspec,'vfx-spec-style'),'PASS')
expect('spec without style',state(fspec,'vfx-spec-style'),None)
bad=clone(sspec); bad['spec']['platforms']['android']['budget']['max_particles']=5000; expect('spec budget over profile',state(bad,'vfx-spec-style'),'FAIL')
bad=clone(sspec); bad['spec']['particle_systems']=[{'id':'s%d'%i,'max_particles':1,'lifetime_seconds':1,'spawn_per_second':1} for i in range(5)]; expect('spec systems over profile',state(bad,'vfx-spec-style'),'FAIL')
bad=clone(sspec); bad['spec']['phases']=[{'name':'anticipation','duration_seconds':0.5},{'name':'impact','duration_seconds':0.2},{'name':'dissipation','duration_seconds':0.3}]; expect('spec phase share',state(bad,'vfx-spec-style'),'FAIL')
bad=clone(sspec); bad['spec']['style']='VFX-style-missing'; expect('spec unknown profile',state(bad,'vfx-spec-style'),'FAIL')
bad=clone(sspec); bad['spec']['platforms']['desktop']=clone(bad['spec']['platforms']['android']); expect('spec platform the profile does not budget',state(bad,'vfx-spec-style'),'WARN')
# vfx-asset evidence: capture, style lint and textures, bound to the fixture's files.
stats=json.loads((cap/'stats.json').read_text(encoding='utf-8'))
# The check re-lints, so the report next to the capture is what vfx_style.py lint prints on this work copy (the
# canned plan fixture report carries perf/golden rows its profile cannot reproduce). It records inputs.stats
# {path, sha256}: the digest of the stats.json it read.
import subprocess
out=subprocess.run([sys.executable,'-B',str(root/'scripts/vfx/vfx_style.py'),'lint','--style',str(auth/style_rel),
    '--recipe',str(project/'Effects/FireBolt/FireBolt.vfxrecipe.json'),'--stats',str(cap/'stats.json'),'--spec',str(auth/spec_rel)],
    capture_output=True,text=True)
assert out.returncode==0,(out.returncode,out.stderr)
report=json.loads(out.stdout)
assert report['status']=='WARN' and report['inputs']['stats']=={'path':str(cap/'stats.json'),'sha256':sha(cap/'stats.json')},report['inputs']
(cap/'vfx-lint.json').write_text(out.stdout,encoding='utf-8',newline='\n')
good=clone(fasset); good['spec'].update(
    capture={'stats_hash':sha(cap/'stats.json'),'seed':stats['seed'],'alive_peak':stats['alive']['peak'],'contact_sheet_hash':stats['contact_sheet']['sha256']},
    style={'profile_id':'VFX-style-001','blob_revision':blob(auth/style_rel)},
    lint={'state':'WARN','report_hash':sha(cap/'vfx-lint.json')},
    textures=[{'kind':'flame','gen_run_id':'AGEN-fire-bolt-glow-001','output_hash':'1'*64,'transform':'luminance_to_alpha','game_texture_hash':'3'*64}])
rows={r.check:r.state for r in plugin.check(good,ctx_for())}
expect('evidence graded',{k:rows[k] for k in ('vfx-asset-capture','vfx-asset-style-lint','vfx-asset-textures','vfx-graph-visual-verification')},
       {'vfx-asset-capture':'PASS','vfx-asset-style-lint':'WARN','vfx-asset-textures':'PASS','vfx-graph-visual-verification':'HUMAN_REQUIRED'})
assert any('recorded lint state is WARN' in x for x in reasons(good,'vfx-asset-style-lint')),reasons(good,'vfx-asset-style-lint')
# capture
bad=clone(good); del bad['spec']['capture']; expect('.vfx without capture',state(bad,'vfx-asset-capture'),'HUMAN_REQUIRED')
bad=clone(good); bad['spec']['capture']['alive_peak']=299; expect('capture differs from stats.json',state(bad,'vfx-asset-capture'),'FAIL')
bad=clone(good); bad['spec']['capture']['contact_sheet_hash']='4'*64; expect('capture contact sheet differs',state(bad,'vfx-asset-capture'),'FAIL')
bad=clone(good); bad['spec']['capture']['stats_hash']='XYZ'; expect('capture malformed',state(bad,'vfx-asset-capture'),'FAIL')
bad=clone(good); bad['spec']['capture']['seed']=-1; expect('capture seed malformed',state(bad,'vfx-asset-capture'),'FAIL')
expect('capture without project roots',state(good,'vfx-asset-capture',ctx_for(roots=False)),'PASS')
prefab=clone(fasset); prefab['spec']['asset_path']='Assets/VFX/a.prefab'; prefab['spec'].pop('capture',None)
expect('prefab without capture',state(prefab,'vfx-asset-capture'),None)
expect('prefab visual review',state(prefab,'vfx-visual-review'),'HUMAN_REQUIRED')
assert any('vfx-visual-review' in x for x in reasons(prefab,'vfx-visual-review'))
# style lint
bad=clone(good); bad['spec']['style']['blob_revision']='0'*40; expect('lint of another profile revision',state(bad,'vfx-asset-style-lint'),'FAIL')
bad=clone(good); bad['spec']['lint']['state']='PASS'; expect('lint state differs from report',state(bad,'vfx-asset-style-lint'),'FAIL')
bad=clone(good); bad['spec']['lint']['state']='FAIL'; expect('lint state FAIL',state(bad,'vfx-asset-style-lint'),'FAIL')
bad=clone(good); bad['spec']['style']['profile_id']='VFX-style-missing'; expect('lint unknown profile',state(bad,'vfx-asset-style-lint'),'FAIL')
bad=clone(good); del bad['spec']['capture']; expect('lint without capture',state(bad,'vfx-asset-style-lint'),'FAIL')
bad=clone(good); bad['spec']['lint']['report_hash']='5'*64; expect('lint report not found',state(bad,'vfx-asset-style-lint'),'NOT_AVAILABLE')
expect('lint without project roots',state(good,'vfx-asset-style-lint',ctx_for(roots=False)),'NOT_AVAILABLE')
named=clone(fspec); named['spec']['style']='VFX-style-other'
expect('spec names another profile',state(good,'vfx-asset-style-lint',ctx_for([(spec_rel,named)])),'FAIL')
named['spec']['style']='VFX-style-001'; bare=clone(fasset)
expect('spec names a profile, no lint past draft',state(bare,'vfx-asset-style-lint',ctx_for([(spec_rel,named)])),'FAIL')
bare['status']='draft'; expect('spec names a profile, no lint at draft',state(bare,'vfx-asset-style-lint',ctx_for([(spec_rel,named)])),'WARN')
# A capture edited after the lint (stats_hash recorded anew): vfx_style.py lint now computes other rows.
original=(cap/'stats.json').read_bytes(); edited=json.loads(original); edited['alive']['peak']=5000
(cap/'stats.json').write_text(json.dumps(edited,indent=2),encoding='utf-8',newline='\n')
bad=clone(good); bad['spec']['capture'].update(stats_hash=sha(cap/'stats.json'),alive_peak=5000)
expect('lint stale against the capture',state(bad,'vfx-asset-style-lint'),'FAIL')
# The {path, sha256} digest recorded at lint time no longer matches: the lint graded another capture and the
# file at its path changed after the lint ran.
why=reasons(bad,'vfx-asset-style-lint')
assert any('graded another capture' in x for x in why),why
assert any('changed after the lint ran' in x for x in why),why
expect('old stats hash no longer found',state(good,'vfx-asset-style-lint'),'NOT_AVAILABLE')
# A legacy report (inputs.stats a bare path, no digest) is re-linted on the edited capture: the rows differ.
report_bytes=(cap/'vfx-lint.json').read_bytes(); legacy=json.loads(report_bytes)
legacy['inputs']['stats']=legacy['inputs']['stats']['path']
(cap/'vfx-lint.json').write_text(json.dumps(legacy,indent=1),encoding='utf-8',newline='\n')
bad['spec']['lint']['report_hash']=sha(cap/'vfx-lint.json')
expect('legacy lint stale against the capture',state(bad,'vfx-asset-style-lint'),'FAIL')
why=reasons(bad,'vfx-asset-style-lint')
assert any('budget-alive' in x for x in why),why
assert any('bare path (legacy' in x for x in why),why
(cap/'stats.json').write_bytes(original)
# The same legacy report on the unchanged capture: a WARN naming the legacy form, never a FAIL by itself.
legacy_ok=clone(good); legacy_ok['spec']['lint']['report_hash']=sha(cap/'vfx-lint.json')
expect('legacy bare-path lint report',state(legacy_ok,'vfx-asset-style-lint'),'WARN')
assert any('bare path (legacy' in x for x in reasons(legacy_ok,'vfx-asset-style-lint')),reasons(legacy_ok,'vfx-asset-style-lint')
(cap/'vfx-lint.json').write_bytes(report_bytes)
# Digest form: the recorded sha256 matches the capture -> the good case above (WARN only from lint.state WARN);
# a recorded digest that is not the capture's stats_hash, or not a SHA-256, FAILs.
for label,value,needle in (('lint digest of another capture','7'*64,'graded another capture'),
                           ('lint digest malformed','not-a-digest','is not a SHA-256')):
    other=json.loads(report_bytes); other['inputs']['stats']['sha256']=value
    (cap/'vfx-lint.json').write_text(json.dumps(other,indent=1),encoding='utf-8',newline='\n')
    case=clone(good); case['spec']['lint']['report_hash']=sha(cap/'vfx-lint.json')
    expect(label,state(case,'vfx-asset-style-lint'),'FAIL')
    assert any(needle in x for x in reasons(case,'vfx-asset-style-lint')),(label,reasons(case,'vfx-asset-style-lint'))
(cap/'vfx-lint.json').write_bytes(report_bytes)
assert not any('legacy' in x or 'changed after' in x for x in reasons(good,'vfx-asset-style-lint')),reasons(good,'vfx-asset-style-lint')
# textures
expect('textures without verified approval past draft',state(good,'vfx-asset-textures',ctx_for(approval={'state':'missing','reasons':['no record']})),'FAIL')
draft=clone(good); draft['status']='draft'
expect('textures without verified approval at draft',state(draft,'vfx-asset-textures',ctx_for(approval={'state':'missing','reasons':['no record']})),'WARN')
bad=clone(good); bad['spec']['textures'][0]['gen_run_id']='AGEN-missing'; expect('textures unknown gen-run',state(bad,'vfx-asset-textures'),'FAIL')
bad['status']='draft'; expect('textures unknown gen-run at draft',state(bad,'vfx-asset-textures'),'WARN')
run_rel,run=base['AGEN-fire-bolt-glow-001']; unapproved=clone(run); unapproved['status']='proposed'
expect('textures gen-run not approved',state(good,'vfx-asset-textures',ctx_for([(run_rel,unapproved)])),'FAIL')
bad=clone(good); bad['spec']['textures'][0]['output_hash']='6'*64; expect('textures output not of the gen-run',state(bad,'vfx-asset-textures'),'FAIL')
bad['status']='draft'; expect('textures output not of the gen-run at draft',state(bad,'vfx-asset-textures'),'FAIL')
other=clone(run); other['spec']['style']['id']='pixel-art'
expect('textures gen-run in another asset-gen style',state(good,'vfx-asset-textures',ctx_for([(run_rel,other)])),'FAIL')
# procedural textures (tests/fixtures/vfx/textures): the file, the entry sha256 and the provenance sha256 agree.
import shutil
shutil.copytree(root/'tests/fixtures/vfx/textures',project/'Textures')
png=sha(project/'Textures/ember-noise.png')
def procedural(prov='Textures/ember-noise.provenance.json',digest=None,path='Textures/ember-noise.png',status=None,**extra):
    a=clone(good); entry={'kind':'noise','source':'procedural','id':'ember-noise','path':path,'sha256':digest or png,'provenance':prov}; entry.update(extra)
    a['spec']['textures']=[entry]
    if status: a['status']=status
    return a
expect('procedural texture with matching provenance',state(procedural(),'vfx-asset-textures'),'PASS')
expect('procedural provenance next to the texture',state(procedural('ember-noise.provenance.json'),'vfx-asset-textures'),'PASS')
mixed=procedural(); mixed['spec']['textures'].insert(0,clone(good['spec']['textures'][0]))
expect('procedural and gen-run textures together',state(mixed,'vfx-asset-textures'),'PASS')
expect('procedural entry sha256 mismatch',state(procedural(digest='9'*64),'vfx-asset-textures'),'FAIL')
expect('procedural entry sha256 mismatch at draft',state(procedural(digest='9'*64,status='draft'),'vfx-asset-textures'),'FAIL')
expect('procedural provenance sha256 mismatch',state(procedural('Textures/ember-noise.wrong-hash.provenance.json'),'vfx-asset-textures'),'FAIL')
assert any('its provenance says' in x for x in reasons(procedural('Textures/ember-noise.wrong-hash.provenance.json'),'vfx-asset-textures'))
expect('procedural provenance missing fields',state(procedural('Textures/ember-noise.missing-fields.provenance.json'),'vfx-asset-textures'),'FAIL')
assert any('lacks version, params' in x for x in reasons(procedural('Textures/ember-noise.missing-fields.provenance.json'),'vfx-asset-textures'))
expect('procedural provenance missing',state(procedural('Textures/absent.provenance.json'),'vfx-asset-textures'),'FAIL')
bad=procedural(); del bad['spec']['textures'][0]['provenance']; expect('procedural entry without provenance',state(bad,'vfx-asset-textures'),'FAIL')
expect('procedural texture file not found',state(procedural(path='Textures/absent.png'),'vfx-asset-textures'),'FAIL')
expect('procedural texture file not found at draft',state(procedural(path='Textures/absent.png',status='draft'),'vfx-asset-textures'),'WARN')
bad=procedural(); bad['spec']['textures'][0]['source']='hand-painted'; expect('texture of an unknown source',state(bad,'vfx-asset-textures'),'FAIL')
expect('procedural entry valid against the vfx-asset schema',plugin._schema_errors(procedural()['spec'],'kinds/vfx-asset.schema.json'),[])
expect('gen-run entry still valid against the vfx-asset schema',plugin._schema_errors(good['spec'],'kinds/vfx-asset.schema.json'),[])
bad=procedural(); del bad['spec']['textures'][0]['sha256']
expect('procedural entry without sha256 is not schema-valid',bool(plugin._schema_errors(bad['spec'],'kinds/vfx-asset.schema.json')),True)
# source ladder (scripts/vfx/data/texture-sources.json): the kind's class decides the source.
def ladder(kind=None,status=None,**over):
    a=clone(good); entry=a['spec']['textures'][0]
    if kind is None: entry.pop('kind',None)
    else: entry['kind']=kind
    entry.update(over)
    if status: a['status']=status
    return a
expect('ladder: organic gen-run without reason',state(ladder('flame'),'vfx-asset-textures'),'PASS')
expect('ladder: data kind gen-run',state(ladder('noise'),'vfx-asset-textures'),'FAIL')
expect('ladder: data kind gen-run at draft',state(ladder('noise',status='draft'),'vfx-asset-textures'),'FAIL')
expect('ladder: data kind gen-run with a reason',state(ladder('noise',reason='AI looked better'),'vfx-asset-textures'),'FAIL')
assert any('noise' in x and 'gen-run is not allowed' in x for x in reasons(ladder('noise'),'vfx-asset-textures')),reasons(ladder('noise'),'vfx-asset-textures')
expect('ladder: shape kind gen-run without reason',state(ladder('spark'),'vfx-asset-textures'),'FAIL')
expect('ladder: shape kind gen-run with a blank reason',state(ladder('spark',reason='  '),'vfx-asset-textures'),'FAIL')
expect('ladder: shape kind gen-run without reason at draft',state(ladder('spark',status='draft'),'vfx-asset-textures'),'WARN')
expect('ladder: shape kind gen-run with a reason',state(ladder('spark',reason='texgen spark candidate lost the glow-core row of the critic'),'vfx-asset-textures'),'PASS')
expect('ladder: albedo kind gen-run',state(ladder('albedo-variation'),'vfx-asset-textures'),'PASS')
expect('ladder: unknown kind',state(ladder('bogus'),'vfx-asset-textures'),'FAIL')
expect('ladder: unknown kind at draft',state(ladder('bogus',status='draft'),'vfx-asset-textures'),'FAIL')
for label,status in (('past draft',None),('at draft','draft')):
    legacy=ladder(None,status=status)
    expect('ladder: entry without kind '+label,state(legacy,'vfx-asset-textures'),'WARN')
    assert any('legacy record: kind missing' in x and 'Texture sources' in x for x in reasons(legacy,'vfx-asset-textures')),reasons(legacy,'vfx-asset-textures')
expect('ladder: kind and reason valid against the vfx-asset schema',plugin._schema_errors(ladder('spark',reason='r')['spec'],'kinds/vfx-asset.schema.json'),[])
expect('ladder: empty reason not schema-valid',bool(plugin._schema_errors(ladder('spark',reason='')['spec'],'kinds/vfx-asset.schema.json')),True)
expect('ladder: procedural data kind',state(procedural(kind='noise'),'vfx-asset-textures'),'PASS')
expect('ladder: procedural shape kind',state(procedural(kind='spark'),'vfx-asset-textures'),'PASS')
expect('ladder: procedural organic kind',state(procedural(kind='flame'),'vfx-asset-textures'),'PASS')
expect('ladder: procedural albedo kind',state(procedural(kind='albedo-variation'),'vfx-asset-textures'),'FAIL')
expect('ladder: procedural unknown kind',state(procedural(kind='bogus'),'vfx-asset-textures'),'FAIL')
bad=procedural(); del bad['spec']['textures'][0]['kind']
expect('ladder: procedural entry without kind',state(bad,'vfx-asset-textures'),'WARN')
bad['status']='draft'; expect('ladder: procedural entry without kind at draft',state(bad,'vfx-asset-textures'),'WARN')
# generators: texgen with a version, or editor-procedural:<kind> of the table; anything else FAILs.
variants=[0]
def variant(**over):
    d=json.loads((project/'Textures/ember-noise.provenance.json').read_text(encoding='utf-8')); d.update(over)
    variants[0]+=1; name='variant-%d.provenance.json'%variants[0]
    (project/'Textures'/name).write_text(json.dumps(d),encoding='utf-8',newline='\n')
    return 'Textures/'+name
expect('generator texgen with a version',state(procedural(variant(generator='texgen')),'vfx-asset-textures'),'PASS')
expect('generator texgen.py path with a version',state(procedural(variant(generator='Tools~/texgen/texgen.py')),'vfx-asset-textures'),'PASS')
expect('generator texgen without a version',state(procedural(variant(version='')),'vfx-asset-textures'),'FAIL')
expect('generator editor-procedural:sixway for a sixway entry',state(procedural(variant(generator='editor-procedural:sixway'),kind='sixway'),'vfx-asset-textures'),'PASS')
editor_kind=procedural(variant(generator='editor-procedural:sixway'))
expect('generator editor-procedural:sixway for a noise entry (editor-kind-mismatch)',state(editor_kind,'vfx-asset-textures'),'FAIL')
assert any('editor-procedural:sixway does not match the entry' in x and 'kind noise' in x for x in reasons(editor_kind,'vfx-asset-textures')),reasons(editor_kind,'vfx-asset-textures')
expect('generator editor-procedural:distortion for a distortion entry',state(procedural(variant(generator='editor-procedural:distortion'),kind='distortion'),'vfx-asset-textures'),'PASS')
# noise has no editor_verb_kind in texture-sources.json (commit 973e1892): the procedural verb has no generator for it.
no_verb=procedural(variant(generator='editor-procedural:noise'))
expect('generator editor-procedural:noise for a noise entry (the verb has no noise kind)',state(no_verb,'vfx-asset-textures'),'FAIL')
assert any('the procedural verb has no generator for kind noise' in x for x in reasons(no_verb,'vfx-asset-textures')),reasons(no_verb,'vfx-asset-textures')
legacy_editor=procedural(variant(generator='editor-procedural:sixway')); del legacy_editor['spec']['textures'][0]['kind']
expect('generator editor-procedural:sixway for an entry without kind',state(legacy_editor,'vfx-asset-textures'),'WARN')
expect('generator editor-procedural:bogus',state(procedural(variant(generator='editor-procedural:bogus')),'vfx-asset-textures'),'FAIL')
needs=procedural(variant(version=''))
assert any('needs a non-empty provenance version' in x for x in reasons(needs,'vfx-asset-textures')),reasons(needs,'vfx-asset-textures')
for generator in ('scripts/vfx/procedural/noise.py','hand-made','editor-procedural:'):
    unknown=procedural(variant(generator=generator))
    expect('unknown generator '+generator,state(unknown,'vfx-asset-textures'),'FAIL')
    assert any('unknown generator '+generator in x and 'editor-procedural:<kind>' in x for x in reasons(unknown,'vfx-asset-textures')),reasons(unknown,'vfx-asset-textures')
expect('unknown generator at draft',state(procedural(variant(generator='hand-made'),status='draft'),'vfx-asset-textures'),'FAIL')
# opt-in rebuild: RPG_FACTORY_VFX_REBUILD=1 re-runs texgen (RPG_FACTORY_TEXGEN, here a stdlib fake) from the texspec
# the provenance names and compares SHA-256; with the variable unset texgen never runs.
fake=str(project/'Textures/fake-texgen.py')
def graded(prov,env,status=None):
    keys=('RPG_FACTORY_VFX_REBUILD','RPG_FACTORY_TEXGEN'); saved={k:os.environ.pop(k,None) for k in keys}
    os.environ.update(env)
    try:
        a=procedural(prov,status=status); return state(a,'vfx-asset-textures'),reasons(a,'vfx-asset-textures')
    finally:
        for k in keys: os.environ.pop(k,None)
        os.environ.update({k:v for k,v in saved.items() if v is not None})
on={'RPG_FACTORY_VFX_REBUILD':'1','RPG_FACTORY_TEXGEN':fake}
expect('rebuild with a matching SHA-256',graded('Textures/ember-noise.rebuild.provenance.json',on)[0],'PASS')
got,why=graded('Textures/ember-noise.drift.provenance.json',on)
expect('rebuild with a mismatched SHA-256',got,'FAIL')
assert any('rebuild of ember-noise.drift.texspec.json gives SHA-256' in x and 'drift' in x for x in why),why
expect('rebuild with a mismatched SHA-256 at draft',graded('Textures/ember-noise.drift.provenance.json',on,'draft')[0],'FAIL')
got,why=graded('Textures/ember-noise.broken.provenance.json',on)
expect('rebuild when texgen fails',got,'FAIL')
assert any('texgen exploded on purpose' in x for x in why),why
expect('rebuild without the variable never runs texgen',graded('Textures/ember-noise.drift.provenance.json',{'RPG_FACTORY_TEXGEN':fake})[0],'PASS')
expect('rebuild variable not 1 never runs texgen',graded('Textures/ember-noise.drift.provenance.json',{'RPG_FACTORY_VFX_REBUILD':'0','RPG_FACTORY_TEXGEN':fake})[0],'PASS')
expect('rebuild of a provenance without texspec',graded('Textures/ember-noise.provenance.json',on)[0],'PASS')
no_texgen={'RPG_FACTORY_VFX_REBUILD':'1','RPG_FACTORY_TEXGEN':str(project/'Textures/absent-texgen.py')}
expect('rebuild with texgen not found past draft',graded('Textures/ember-noise.rebuild.provenance.json',no_texgen)[0],'FAIL')
expect('rebuild with texgen not found at draft',graded('Textures/ember-noise.rebuild.provenance.json',no_texgen,'draft')[0],'WARN')
no_texspec=variant(texspec='absent.texspec.json')
expect('rebuild with texspec not found past draft',graded(no_texspec,on)[0],'FAIL')
expect('rebuild with texspec not found at draft',graded(no_texspec,on,'draft')[0],'WARN')
# critique (tests/fixtures/vfx/critique, rpg-factory.vfx-critique/1): the record sits next to the capture's stats.json.
crit=root/'tests/fixtures/vfx/critique'
def critiqued(name,status=None,src=None):
    dst=cap/name
    if src is None: shutil.copyfile(crit/name,dst)
    else: dst.write_text(json.dumps(src,indent=2),encoding='utf-8',newline='\n')
    a=clone(good); a['spec']['critique']={'path':name,'sha256':sha(dst)}
    if status: a['status']=status
    return a
expect('critique fixtures valid against the schema',{p.name:bool(plugin._schema_errors(json.loads(p.read_text(encoding='utf-8')),'vfx-critique.schema.json')) for p in sorted(crit.glob('*.json'))},
       {p.name:p.name in {'bad-independence.critique.json','invalid.critique.json','missing-hash.critique.json'} for p in sorted(crit.glob('*.json'))})
expect('critique good',state(critiqued('good.critique.json'),'vfx-critique'),'PASS')
checklist=plugin._schema_doc('vfx-critique.schema.json')['$defs']['required_rows']['const']
documented=re.findall(r'^- \*\*([AB]\d+)\b',(root/'skills/vfx-graph/references/critique.md').read_text(encoding='utf-8'),re.M)
advisory_only=['B17','B18','B19','B20']  # [pixelfx bar] rows: documented in critique.md, advisory for presence, outside the required checklist
expect('critique.md documents exactly the advisory rows B17-B20 beyond the checklist',sorted(rid for rid in documented if rid not in checklist),advisory_only)
expect('critique checklist matches the fixed A/B ids and tiers',checklist,{rid:rid[0] for rid in documented if rid not in advisory_only})
expect('critique checklist contains eight A and sixteen B rows',len(checklist),24)
expect('critique omitted row fixture',state(critiqued('omitted-row.critique.json'),'vfx-critique'),'FAIL')
expect('critique tier demotion fixture',state(critiqued('tier-demotion.critique.json'),'vfx-critique'),'FAIL')
baseline=json.loads((crit/'good.critique.json').read_text(encoding='utf-8'))
for rid,tier in checklist.items():
    src=clone(baseline); src['rows']=[r for r in src['rows'] if r['id']!=rid]
    bad=critiqued('omitted.critique.json',src=src)
    expect('critique missing '+rid,state(bad,'vfx-critique'),'FAIL')
    assert any('missing required checklist row '+rid+' (tier '+tier+')' in x for x in reasons(bad,'vfx-critique'))
    src=clone(baseline); next(r for r in src['rows'] if r['id']==rid)['tier']='D'
    bad=critiqued('demoted.critique.json',src=src)
    expect('critique demoted '+rid,state(bad,'vfx-critique'),'FAIL')
    assert any('required checklist row '+rid+' must have tier '+tier in x for x in reasons(bad,'vfx-critique'))
src=clone(baseline); src['rows']=[{'id':'polish','tier':'D','grade':'PASS'}]
expect('critique only advisory rows',state(critiqued('advisory-only.critique.json',src=src),'vfx-critique'),'FAIL')
bad=critiqued('missing-hash.critique.json')
expect('critique missing stats_hash',state(bad,'vfx-critique'),'FAIL')
assert any('missing stats_hash' in x for x in reasons(bad,'vfx-critique'))
src=clone(baseline); src['stats_hash']='f'*64
bad=critiqued('wrong-stats-hash.critique.json',src=src)
expect('critique stats_hash differs from capture record',state(bad,'vfx-critique'),'FAIL')
assert any('differs from spec.capture.stats_hash' in x for x in reasons(bad,'vfx-critique'))
assert any('differs from resolved stats.json SHA-256' in x for x in reasons(bad,'vfx-critique'))
bad=critiqued('good.critique.json'); del bad['spec']['capture']
expect('critique without bound capture',state(bad,'vfx-critique'),'FAIL')
expect('critique schema-valid asset spec',plugin._schema_errors(critiqued('good.critique.json')['spec'],'kinds/vfx-asset.schema.json'),[])
expect('critique graded by its builder',state(critiqued('builder-graded.critique.json'),'vfx-critique'),'FAIL')
assert any('graded by its builder' in x for x in reasons(critiqued('builder-graded.critique.json'),'vfx-critique'))
expect('critique graded by its builder at draft',state(critiqued('builder-graded.critique.json',status='draft'),'vfx-critique'),'FAIL')
expect('critique ungraded A row',state(critiqued('ungraded-a.critique.json'),'vfx-critique'),'FAIL')
assert any('ungraded (NOT_RUN)' in x for x in reasons(critiqued('ungraded-a.critique.json'),'vfx-critique'))
expect('critique B row N/A without a note',state(critiqued('na-without-note.critique.json'),'vfx-critique'),'FAIL')
expect('critique B row without evidence',state(critiqued('no-evidence-b.critique.json'),'vfx-critique'),'FAIL')
assert any('has no evidence' in x for x in reasons(critiqued('no-evidence-b.critique.json'),'vfx-critique'))
expect('critique FAIL row',state(critiqued('fail-row.critique.json'),'vfx-critique'),'FAIL')
expect('critique not valid against the schema',state(critiqued('invalid.critique.json'),'vfx-critique'),'FAIL')
bad=critiqued('good.critique.json'); bad['spec']['critique']['sha256']='8'*64; expect('critique sha256 mismatch',state(bad,'vfx-critique'),'FAIL')
assert any('changed after it was recorded' in x for x in reasons(bad,'vfx-critique'))
src=json.loads((crit/'good.critique.json').read_text(encoding='utf-8')); src['grader_session']=''
expect('critique with an empty grader',state(critiqued('empty-grader.critique.json',src=src),'vfx-critique'),'FAIL')
src=json.loads((crit/'good.critique.json').read_text(encoding='utf-8')); src['rows'][2]['grade']='WARN'
expect('critique WARN row',state(critiqued('warn.critique.json',src=src),'vfx-critique'),'WARN')
nocrit=clone(good); nocrit['spec'].pop('critique',None); nocrit_draft=clone(nocrit); nocrit_draft['status']='draft'
expect('no critique past draft',state(nocrit,'vfx-critique'),'FAIL')
expect('no critique at draft',state(nocrit_draft,'vfx-critique'),'WARN')
bad=clone(good); bad['spec']['critique']={'path':'absent.critique.json','sha256':'8'*64}; expect('critique not found',state(bad,'vfx-critique'),'NOT_AVAILABLE')
expect('critique without project roots',state(critiqued('good.critique.json'),'vfx-critique',ctx_for(roots=False)),'NOT_AVAILABLE')
bad=clone(good); bad['spec']['critique']={'path':'','sha256':'XYZ'}; expect('critique record malformed',state(bad,'vfx-critique'),'FAIL')
# Recapturing with the same frame filenames still invalidates the old critique's stats hash.
stale=critiqued('good.critique.json')
edited=json.loads(original); edited['seed']=stats['seed']+1
(cap/'stats.json').write_text(json.dumps(edited,indent=2),encoding='utf-8',newline='\n')
stale['spec']['capture']['stats_hash']=sha(cap/'stats.json')
expect('critique reused after recapture with identical filenames',state(stale,'vfx-critique'),'FAIL')
assert any('differs from spec.capture.stats_hash' in x for x in reasons(stale,'vfx-critique'))
# Also detect an old capture record when the critique path still resolves beside the changed stats file.
stale['spec']['capture']['stats_hash']=baseline['stats_hash']; stale['spec']['critique']['path']=str(cap/'good.critique.json')
expect('critique and asset both stale against resolved stats',state(stale,'vfx-critique'),'FAIL')
assert any('differs from resolved stats.json SHA-256' in x for x in reasons(stale,'vfx-critique'))
fresh=clone(baseline); fresh['stats_hash']=sha(cap/'stats.json')
updated=critiqued('fresh.critique.json',src=fresh); updated['spec']['capture']['stats_hash']=fresh['stats_hash']
expect('critique regraded for the recapture',state(updated,'vfx-critique'),'PASS')
(cap/'stats.json').write_bytes(original)
# A critique's evidence frame must be a frame of the capture when the capture lists its frames.
edited=json.loads(original); edited['frames']=[{'t':0.5,'file':'frame-00.50.png','sha256':'a'*64,'mean_luminance':0.2,'max_luminance':0.9}]
(cap/'stats.json').write_text(json.dumps(edited,indent=2),encoding='utf-8',newline='\n')
src=clone(baseline); src['stats_hash']=sha(cap/'stats.json')
framed=critiqued('good.critique.json',src=src); framed['spec']['capture']['stats_hash']=src['stats_hash']
expect('critique evidence frame not in the capture',state(framed,'vfx-critique'),'FAIL')
assert any('frame-00.25.png is not a frame of the capture' in x for x in reasons(framed,'vfx-critique')),reasons(framed,'vfx-critique')
edited['frames'].append({'t':0.25,'file':'frame-00.25.png','sha256':'b'*64,'mean_luminance':0.2,'max_luminance':0.9})
(cap/'stats.json').write_text(json.dumps(edited,indent=2),encoding='utf-8',newline='\n')
src['stats_hash']=sha(cap/'stats.json')
framed=critiqued('good.critique.json',src=src); framed['spec']['capture']['stats_hash']=src['stats_hash']
expect('critique evidence frames in the capture',state(framed,'vfx-critique'),'PASS')
(cap/'stats.json').write_bytes(original)
# A report recorded with inputs.golden (vfx_style.py lint --golden): the re-lint passes the golden folder through,
# resolved like the other recorded inputs; a missing folder is NOT_AVAILABLE, a dropped one recomputes other rows.
lint_fx=root/'tests/fixtures/vfx/lint'
gdir=project/'Golden'; shutil.copytree(root/'tests/fixtures/vfx/golden',gdir)
geff=project/'Effects/Golden1'; geff.mkdir(parents=True); shutil.copyfile(lint_fx/'good.vfxrecipe.json',geff/'Golden1.vfxrecipe.json')
gcap=project/'Captures/Golden1/seed-1234-gameplay-dusk'; gcap.mkdir(parents=True); shutil.copyfile(lint_fx/'good.stats.json',gcap/'stats.json')
gstyle=clone(style); gstyle['id']='VFX-style-004'; gstyle['spec']['golden']={'max_histogram_distance':0.25}; dump(auth/'vfx/style/golden.md',gstyle)
gctx=lambda: ctx_for([('vfx/style/golden.md',gstyle)],drop=['VFX-style-001'])
gres=plugin._vfx_style().lint({'--style':str(auth/'vfx/style/golden.md'),'--recipe':str(geff/'Golden1.vfxrecipe.json'),
    '--stats':str(gcap/'stats.json'),'--golden':str(gdir)})
assert gres['status'] in ('PASS','WARN'),gres['status']
assert any(r['id']=='golden-histogram' and r['state']=='PASS' for r in gres['rows']),[r for r in gres['rows'] if r['id']=='golden-histogram']
gres['inputs'].update(recipe={'path':'project/Effects/Golden1/Golden1.vfxrecipe.json','sha256':gres['inputs']['recipe']['sha256']},
    stats={'path':'project/Captures/Golden1/seed-1234-gameplay-dusk/stats.json','sha256':gres['inputs']['stats']['sha256']},golden='project/Golden')
assert gres['inputs']['stats']['sha256']==sha(gcap/'stats.json'),gres['inputs']['stats']
def golden_asset(report):
    (gcap/'vfx-lint.json').write_text(json.dumps(report,indent=2),encoding='utf-8',newline='\n')
    a=clone(good); gs=json.loads((gcap/'stats.json').read_text(encoding='utf-8'))
    a['spec'].update(capture={'stats_hash':sha(gcap/'stats.json'),'seed':gs['seed'],'alive_peak':gs['alive']['peak']},
        style={'profile_id':'VFX-style-004','blob_revision':blob(auth/'vfx/style/golden.md')},
        lint={'state':report['status'],'report_hash':sha(gcap/'vfx-lint.json')})
    return a
expect('lint recorded with inputs.golden re-lints to the same rows',state(golden_asset(gres),'vfx-asset-style-lint',gctx()),gres['status'])
dropped=clone(gres); dropped['inputs']['golden']=None
expect('lint report without its golden input recomputes other rows',state(golden_asset(dropped),'vfx-asset-style-lint',gctx()),'FAIL')
assert any('golden-histogram' in x for x in reasons(golden_asset(dropped),'vfx-asset-style-lint',gctx())),reasons(golden_asset(dropped),'vfx-asset-style-lint',gctx())
absolute=clone(gres); absolute['inputs']['golden']=str(gdir)
expect('lint recorded with an absolute inputs.golden',state(golden_asset(absolute),'vfx-asset-style-lint',gctx()),gres['status'])
asset_g=golden_asset(gres); gdir.rename(project/'Golden-moved')
expect('lint with its golden folder missing is not a PASS',state(asset_g,'vfx-asset-style-lint',gctx()),'NOT_AVAILABLE')
assert any('golden anchors folder project/Golden not found' in x for x in reasons(asset_g,'vfx-asset-style-lint',gctx())),reasons(asset_g,'vfx-asset-style-lint',gctx())
(project/'Golden-moved').rename(gdir)
# vfx-critique names its grader_model and independence (the rule of vfx_plan.py grade_critic).
expect('critique good names grader_model and independence',state(critiqued('good.critique.json'),'vfx-critique'),'PASS')
for fx,needle in (('no-grader-model.critique.json','no grader_model'),('no-independence.critique.json','no valid independence')):
    expect('critique fixture '+fx,state(critiqued(fx),'vfx-critique'),'FAIL')
    assert any(needle in x for x in reasons(critiqued(fx),'vfx-critique')),(fx,reasons(critiqued(fx),'vfx-critique'))
    expect('critique fixture '+fx+' at draft',state(critiqued(fx,status='draft'),'vfx-critique'),'FAIL')
src=json.loads((crit/'good.critique.json').read_text(encoding='utf-8')); src['grader_model']='  '
expect('critique with a blank grader_model',state(critiqued('blank-model.critique.json',src=src),'vfx-critique'),'FAIL')
# loop specs (profile timing.loop, spec.loop): graded on the loop bands, never on the one-shot phase shares.
LOOP_BANDS={'phases':['onset','sustain','fade-out'],'onset_seconds':{'min':0.2,'max':0.6},'period_seconds':{'min':1.5,'max':4.0},
            'fade_out_seconds':{'min':0.3,'max':1.2},'max_fade_out_to_build_up_ratio':1.0}
def loop_style(sid,ratio=1.0,ramp_order=None):
    st_=clone(style); st_['id']=sid; st_['spec']['timing']['loop']=dict(LOOP_BANDS,max_fade_out_to_build_up_ratio=ratio)
    if ramp_order:
        st_['spec']['palette']['elements']['fire'].update(ramp=['edge','body','core'],ramp_order=ramp_order)
    rel='vfx/style/%s.md'%sid.lower(); dump(auth/rel,st_); return (rel,st_)
loop_ctx=lambda *items: ctx_for(list(items),drop=['VFX-style-001'])
lstyle=loop_style('VFX-style-005'); lctx=loop_ctx(lstyle)
def loop_spec(sid='VFX-style-005',onset=0.4,period=2.0,fade=0.6,brightness=0.7,loop=True):
    a=clone(sspec); a['id']='VFX-spec-loop'; a['spec']['style']=sid; a['spec']['duration_seconds']=onset+period+fade
    a['spec']['triggers']=['GAME_EVENT_TYPE_ABILITY_CAST']
    a['spec']['phases']=[{'name':'onset','duration_seconds':onset},{'name':'sustain','duration_seconds':period},{'name':'fade-out','duration_seconds':fade}]
    if loop: a['spec']['loop']={'onset_seconds':onset,'period_seconds':period,'fade_out_seconds':fade,'steady_brightness':brightness}
    return a
expect('loop spec in the bands',state(loop_spec(),'vfx-spec-style',lctx),'PASS')
expect('loop spec at the band edges',state(loop_spec(onset=0.2,period=4.0,fade=1.2),'vfx-spec-style',lctx),'PASS')
for label,kw,needle in (('onset below its band',dict(onset=0.1),'onset_seconds 0.1'),('onset above its band',dict(onset=0.8),'onset_seconds 0.8'),
                        ('period below its band',dict(period=1.0),'period_seconds 1'),('period above its band',dict(period=5.0),'period_seconds 5'),
                        ('fade-out below its band',dict(fade=0.1),'fade_out_seconds 0.1'),('fade-out above its band',dict(fade=1.5),'fade_out_seconds 1.5'),
                        ('steady_brightness above 1',dict(brightness=1.5),'steady_brightness')):
    expect('loop spec: '+label,state(loop_spec(**kw),'vfx-spec-style',lctx),'FAIL')
    assert any(needle in x for x in reasons(loop_spec(**kw),'vfx-spec-style',lctx)),(label,reasons(loop_spec(**kw),'vfx-spec-style',lctx))
bad=loop_spec(loop=False); expect('loop spec without spec.loop',state(bad,'vfx-spec-style',lctx),'FAIL')
assert any('no spec.loop' in x for x in reasons(bad,'vfx-spec-style',lctx)),reasons(bad,'vfx-spec-style',lctx)
bad=loop_spec(); bad['spec']['phases'][1]['duration_seconds']=2.5; expect('loop spec phases disagree with spec.loop',state(bad,'vfx-spec-style',lctx),'FAIL')
assert any('phase sustain is 2.5 s but spec.loop.period_seconds is 2 s' in x for x in reasons(bad,'vfx-spec-style',lctx)),reasons(bad,'vfx-spec-style',lctx)
bad=loop_spec(); bad['spec']['phases'][1]['duration_seconds']=2.01; expect('loop spec phase within the sum tolerance',state(bad,'vfx-spec-style',lctx),'PASS')
bad=loop_spec(); del bad['spec']['loop']['steady_brightness']; expect('loop spec without steady_brightness',state(bad,'vfx-spec-style',lctx),'FAIL')
tight=loop_style('VFX-style-006',ratio=0.2)
bad=loop_spec(sid='VFX-style-006',fade=1.0); expect('loop spec fade-out above the build-up ratio',state(bad,'vfx-spec-style',loop_ctx(tight)),'FAIL')
assert any('build-up' in x for x in reasons(bad,'vfx-spec-style',loop_ctx(tight))),reasons(bad,'vfx-spec-style',loop_ctx(tight))
bad=loop_spec('VFX-style-001'); expect('loop spec against a profile without timing.loop',state(bad,'vfx-spec-style'),'FAIL')
assert any('no timing.loop' in x for x in reasons(bad,'vfx-spec-style')),reasons(bad,'vfx-spec-style')
# a one-shot spec is graded as before, also against a profile that has timing.loop.
one=clone(sspec); one['spec']['style']='VFX-style-005'
expect('one-shot spec against a loop-capable profile',state(one,'vfx-spec-style',lctx),'PASS')
bad=clone(one); bad['spec']['phases']=[{'name':'anticipation','duration_seconds':0.5},{'name':'impact','duration_seconds':0.2},{'name':'dissipation','duration_seconds':0.3}]
expect('one-shot spec out of its shares against a loop-capable profile',state(bad,'vfx-spec-style',lctx),'FAIL')
expect('one-shot spec unchanged by the loop rule',state(sspec,'vfx-spec-style'),'PASS')
expect('loop spec valid against the vfx-spec schema',plugin._schema_errors(loop_spec()['spec'],'kinds/vfx-spec.schema.json'),[])
# luminance textures name the ramp they are coloured from: gradient {element, ramp_order} equals the profile's.
lum=loop_style('VFX-style-007',ramp_order='luminance'); lumctx=loop_ctx(lum)
def luminous(profile_id,gradient=None,status=None,procedural_entry=True):
    if procedural_entry: a=procedural(status=status,use='luminance',**({'gradient':gradient} if gradient else {}))
    else:
        a=clone(good); a['spec']['textures'][0]['use']='luminance'
        if gradient: a['spec']['textures'][0]['gradient']=gradient
    a['spec']['style']['profile_id']=profile_id
    return a
grad=lambda element='fire',order='luminance': {'element':element,'ramp_order':order}
expect('luminance texture with a matching ramp order',state(luminous('VFX-style-007',grad()),'vfx-asset-textures',lumctx),'PASS')
bad=luminous('VFX-style-007'); expect('luminance texture without a gradient',state(bad,'vfx-asset-textures',lumctx),'FAIL')
assert any('name gradient {element, ramp_order}' in x and 'ember-noise' in x for x in reasons(bad,'vfx-asset-textures',lumctx)),reasons(bad,'vfx-asset-textures',lumctx)
expect('luminance texture without a gradient at draft',state(luminous('VFX-style-007',status='draft'),'vfx-asset-textures',lumctx),'FAIL')
bad=luminous('VFX-style-007',grad(order='over-life')); expect('luminance texture with a mismatched ramp order',state(bad,'vfx-asset-textures',lumctx),'FAIL')
assert any('differs from ramp_order luminance' in x for x in reasons(bad,'vfx-asset-textures',lumctx)),reasons(bad,'vfx-asset-textures',lumctx)
expect('luminance texture over-life ramp, profile without ramp_order',state(luminous('VFX-style-001',grad(order='over-life')),'vfx-asset-textures'),'PASS')
expect('luminance texture luminance ramp, profile without ramp_order',state(luminous('VFX-style-001',grad(order='luminance')),'vfx-asset-textures'),'FAIL')
bad=luminous('VFX-style-007',grad(element='water')); expect('luminance texture with an unknown palette element',state(bad,'vfx-asset-textures',lumctx),'FAIL')
assert any('not an element of the profile palette' in x for x in reasons(bad,'vfx-asset-textures',lumctx))
bad=luminous('VFX-style-007',{'element':'fire'}); expect('luminance texture with a gradient without ramp_order',state(bad,'vfx-asset-textures',lumctx),'FAIL')
expect('gen-run luminance texture without a gradient',state(luminous('VFX-style-001',procedural_entry=False),'vfx-asset-textures'),'FAIL')
expect('gen-run luminance texture with a gradient',state(luminous('VFX-style-001',grad(order='over-life'),procedural_entry=False),'vfx-asset-textures'),'PASS')
bad=procedural(use='sepia'); expect('texture with an unknown use',state(bad,'vfx-asset-textures'),'FAIL')
expect('colour texture needs no gradient',state(procedural(use='color'),'vfx-asset-textures'),'PASS')
expect('luminance texture entry valid against the vfx-asset schema',plugin._schema_errors(luminous('VFX-style-007',grad())['spec'],'kinds/vfx-asset.schema.json'),[])
expect('luminance gen-run entry valid against the vfx-asset schema',plugin._schema_errors(luminous('VFX-style-001',grad(order='over-life'),procedural_entry=False)['spec'],'kinds/vfx-asset.schema.json'),[])
expect('gradient without ramp_order is not schema-valid',bool(plugin._schema_errors(luminous('VFX-style-007',{'element':'fire'})['spec'],'kinds/vfx-asset.schema.json')),True)
for sid in ('vfx-style-005','vfx-style-006','vfx-style-007'): (auth/('vfx/style/%s.md'%sid)).unlink()
# vfx_plan.py look-target: a ref.json with status approved counts only with an approval record of its current bytes.
pc=st.parent/'plan-done'; shutil.copytree(root/'tests/fixtures/vfx/plan/done',pc); pauth=pc/'authoring'; pproject=pc/'project'
def board(label):
    out=subprocess.run([sys.executable,'-B',str(root/'scripts/vfx/vfx_plan.py'),'--json','--effect','fire-bolt','--root',str(pauth),'--project',str(pproject)],
        capture_output=True,text=True,env=dict(os.environ,RPG_FACTORY_STATE_DIR=str(pc/'plan-state')))
    assert out.returncode==0,(label,out.returncode,out.stderr)
    plan=json.loads(out.stdout); step=next(x for x in plan['steps'] if x['id']=='look-target')
    return step['state'],' '.join(step['evidence']),{e['id']:e['state'] for e in plan['context']['references']}
expect('plan: approved refs with approval records',board('records')[0],'DONE')
rec_dir=pauth/'approvals/fire-bolt-contact-fixture'; rec_bak=pc/'ref-record-bak'; shutil.move(str(rec_dir),str(rec_bak))
got,evidence,refs=board('no record')
expect('plan: ref.json approved without an approval record',(got,refs['fire-bolt-contact-fixture']),('NEEDS_APPROVAL','NEEDS_APPROVAL'))
assert 'fire-bolt-contact-fixture: status approved, but no approval record under approvals/fire-bolt-contact-fixture/' in evidence,evidence
expect('plan: the other refs keep their records',[v for k,v in refs.items() if k!='fire-bolt-contact-fixture'],['DONE']*3)
shutil.move(str(rec_bak),str(rec_dir))
ref_file=pauth/'vfx/references/fire-bolt-contact-fixture/ref.json'; ref_bytes=ref_file.read_bytes()
ref_file.write_bytes(ref_bytes.replace(b'Synthetic planner fixture',b'Edited after approval'))
got,evidence,refs=board('stale record')
expect('plan: ref.json edited after its approval record',(got,refs['fire-bolt-contact-fixture']),('NEEDS_APPROVAL','NEEDS_APPROVAL'))
assert 'names another revision' in evidence,evidence
ref_file.write_bytes(ref_bytes)
expect('plan: ref.json restored with its approval record',board('restored')[0],'DONE')
# only a person's record of the gate vfx-reference-approval counts: another gate, no person and an agent do not
rec_file=next(rec_dir.glob('vfx-reference-approval-*.json')); rec_good=rec_file.read_text(encoding='utf-8'); rec_obj=json.loads(rec_good)
for label,edit in (('another gate',{'gate':'vfx-visual-review'}),('no person',{'by':' '}),('an agent record',{'author_kind':'agent'})):
    rec_file.write_text(json.dumps(dict(rec_obj,**edit)),encoding='utf-8')
    got,evidence,refs=board(label)
    expect('plan: approval record with %s'%label,(got,refs['fire-bolt-contact-fixture']),('NEEDS_APPROVAL','NEEDS_APPROVAL'))
    assert 'no approval record under approvals/fire-bolt-contact-fixture/' in evidence,(label,evidence)
rec_file.write_text(rec_good,encoding='utf-8')
expect('plan: the person\'s record restored',board('record restored')[0],'DONE')
print('VFX style and evidence checks: %d passed, 0 failed' % n)
PY
python3 -B "$ROOT/scripts/checks/artifact-lint.py" "$T/authoring" --registry "$ROOT/registry.json"
# The shared lifecycle rejects a direct draft -> released shortcut.
git -C "$T/authoring" init -q -b main
git -C "$T/authoring" -c user.name=VFX -c user.email=vfx@example.test add -A
git -C "$T/authoring" -c user.name=VFX -c user.email=vfx@example.test commit -qm templates
python3 -B - "$T/authoring" <<'PY'
import json,pathlib,sys
root=pathlib.Path(sys.argv[1]); p=root/'vfx/specs/shortcut.artifact.json'
data=json.loads((root/'vfx/specs/vfx-spec.artifact.json').read_text()); data['id']='VFX-shortcut-001'; data['status']='draft'; p.write_text(json.dumps(data))
PY
git -C "$T/authoring" -c user.name=VFX -c user.email=vfx@example.test add -A
git -C "$T/authoring" -c user.name=VFX -c user.email=vfx@example.test commit -qm draft
python3 -B - "$T/authoring/vfx/specs/shortcut.artifact.json" <<'PY'
import json,pathlib,sys
p=pathlib.Path(sys.argv[1]); data=json.loads(p.read_text()); data['status']='released'; p.write_text(json.dumps(data))
PY
git -C "$T/authoring" -c user.name=VFX -c user.email=vfx@example.test add -A
git -C "$T/authoring" -c user.name=VFX -c user.email=vfx@example.test commit -qm shortcut
if python3 -B "$ROOT/scripts/checks/artifact-quality.py" "$T/authoring" --registry "$ROOT/registry.json" --domain vfx --json > "$T/quality.json"; then echo 'Lifecycle shortcut unexpectedly passed' >&2; exit 1; fi
jq -e '[.results[] | select(.artifact == "VFX-shortcut-001" and .check == "lifecycle" and .state == "FAIL" and (any(.reasons[]; contains("illegal transition draft -> released"))))] | length == 1' "$T/quality.json" >/dev/null
python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/no-project" Assets/Particle.prefab > "$T/adapter.json" || true
jq -e '.state == "NOT_AVAILABLE"' "$T/adapter.json" >/dev/null
mkdir -p "$T/unity/Assets/VFX"
cat > "$T/unity/Assets/VFX/test.prefab" <<'EOF'
ParticleSystem:
  maxNumParticles: 12
  startLifetime: 0.4
  looping: 0
  duration: 1.2
EOF
printf 'guid: abcdef1234567890\n' > "$T/unity/Assets/VFX/test.prefab.meta"
printf '{"max_particles":16}\n' > "$T/budget.json"
python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" Assets/VFX/test.prefab --budget-json "$T/budget.json" > "$T/present.json" || true
jq -e '.state == "HUMAN_REQUIRED" and .fields.max_particles == "12" and .guid == "abcdef1234567890" and (.comparisons|index("max_particles") != null)' "$T/present.json" >/dev/null
python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" Assets/VFX/test.prefab > "$T/missing-budget.json" || true
jq -e '.state == "HUMAN_REQUIRED" and any(.reasons[]; contains("spec budget missing"))' "$T/missing-budget.json" >/dev/null
python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" --guid abcdef1234567890 --budget-json "$T/budget.json" > "$T/guid.json" || true
jq -e '.state == "HUMAN_REQUIRED" and (.asset | contains("test.prefab"))' "$T/guid.json" >/dev/null
printf '{"max_particles":4}\n' > "$T/budget.json"
if python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" Assets/VFX/test.prefab --budget-json "$T/budget.json" > "$T/over-budget.json"; then echo 'Unity adapter budget overrun unexpectedly passed' >&2; exit 1; fi
jq -e '.state == "FAIL" and any(.reasons[]; contains("exceed spec budget"))' "$T/over-budget.json" >/dev/null
python3 -B - "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" <<'PY'
import importlib.util,pathlib,sys
spec=importlib.util.spec_from_file_location('unity_vfx',sys.argv[1]); module=importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
for value in (float('nan'),float('inf'),-1,2.5):
    result=module.inspect(sys.argv[2],'Assets/VFX/test.prefab',budget={'max_particles':value})
    assert result['state']=='FAIL' and result['comparisons']==[] and any('finite non-negative integer' in reason for reason in result['reasons']), (value,result)
print('Unity invalid numeric budgets: 4 passed, 0 failed')
PY
# A prefab with several ParticleSystems: the effect budget covers their sum, not only the first one.
cat > "$T/unity/Assets/VFX/multi.prefab" <<'EOF'
--- !u!198 &1
ParticleSystem:
  maxNumParticles: 10
--- !u!198 &2
ParticleSystem:
  maxNumParticles: 12
EOF
printf '{"max_particles":16}\n' > "$T/budget.json"
if python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" Assets/VFX/multi.prefab --budget-json "$T/budget.json" > "$T/multi.json"; then echo 'Unity adapter ignored the second ParticleSystem' >&2; exit 1; fi
jq -e '.state == "FAIL" and .fields.max_particles == "22" and .fields.particle_systems == 2' "$T/multi.json" >/dev/null
printf '{"max_particles":30}\n' > "$T/budget.json"
python3 -B "$ROOT/scripts/adapters/vfx/unity.py" "$T/unity" Assets/VFX/multi.prefab --budget-json "$T/budget.json" > "$T/multi-ok.json" || true
jq -e '.state != "FAIL" and (.comparisons|index("max_particles") != null)' "$T/multi-ok.json" >/dev/null
python3 -B - "$ROOT" "$T" <<'PY'
import json,pathlib,sys
r=pathlib.Path(sys.argv[1]); t=pathlib.Path(sys.argv[2])
spec={'id':'workflow','title':'VFX task','goal':'Author production effect','targets':[{'id':'effect','kind':'vfx-spec','domain':'vfx','sources':[],'acceptance':['Spec meets event and budget requirements']}],'existing':[]}
(t/'workflow.json').write_text(json.dumps(spec))
PY
python3 -B "$ROOT/scripts/factory-workflow.py" plan "$T/workflow.json" --json > "$T/plan.json"
jq -e '.nodes.effect.domain == "vfx" and .nodes.effect.lead_skill == "vfx" and (.waves|length) == 3 and (.nodes|keys|length) == 3' "$T/plan.json" >/dev/null
python3 -B "$ROOT/scripts/factory-workflow.py" status "$T/workflow.json" --json > "$T/status.json"
jq -e '.states.effect == "blocked" and (.waves|length) == 3' "$T/status.json" >/dev/null
# A changed upstream blob revision marks an existing VFX artifact stale.
python3 -B - "$T/authoring" "$T/workflow.json" <<'PY'
import json,pathlib,sys
root=pathlib.Path(sys.argv[1]); workflow=pathlib.Path(sys.argv[2])
(root/'design/features').mkdir(parents=True,exist_ok=True)
design={'id':'DS-event-001','kind':'feature-spec','domain':'design','status':'approved','rev':'new'}
effect={'id':'effect','kind':'vfx-spec','domain':'vfx','status':'approved','upstream':[{'id':'DS-event-001','rev':'0000000000000000000000000000000000000000'}]}
(root/'design/features/DS-event-001.artifact.json').write_text(json.dumps(design))
(root/'vfx/specs/effect.artifact.json').write_text(json.dumps(effect))
workflow.write_text(json.dumps({'id':'workflow','title':'VFX task','goal':'Author production effect','targets':[{'id':'effect','kind':'vfx-spec','domain':'vfx','sources':[],'acceptance':[]}],'existing':[]}))
PY
python3 -B "$ROOT/scripts/factory-workflow.py" status "$T/workflow.json" --authoring "$T/authoring" --json > "$T/stale.json"
jq -e '.states.effect == "stale" and (.stale_upstream|length) == 1' "$T/stale.json" >/dev/null
echo 'vfx workflow: PASS'
