"""Launch a separate 60 MHz baseline from the user's known dual-engine config."""
import json, pathlib, re, subprocess, sys, os, time
P=pathlib.Path
base=P(sys.argv[1]).resolve()
os.chdir(P(__file__).resolve().parent)
cfg=json.loads(base.read_text())
macro='RM_IHPSG13_1P_256x16_c2_bm_bist'
m=cfg['MACROS'][macro]
assert cfg['DESIGN_NAME']=='onyx_dual'
assert set(m['instances'])=={'u_imem0','u_imem1'}
assert not cfg.get('SYNTH_DEFINES') or 'ONYX_GENERIC' not in str(cfg['SYNTH_DEFINES'])
for path in m['lef']+m['gds']+m['spice']+sum(m['lib'].values(),[]):
    if not P(path).is_file(): sys.exit('Expected absolute PDK path: '+path)
m['vh']=['dir::imem.vh']
cfg.update(DESIGN_NAME='onyx_top',CLOCK_PERIOD=16.666667,CLOCK_PORT='clk',
    VERILOG_FILES=['dir::onyx_'+x+'.sv' for x in 'pkg decoder io engine dual top'.split()],
    RUN_POST_GRT_DESIGN_REPAIR=True,RUN_POST_GRT_RESIZER_TIMING=True,
    GRT_RESIZER_SETUP_SLACK_MARGIN=4.5,
    STA_CORNERS=['nom_fast_1p32V_m40C','nom_slow_1p08V_125C','nom_typ_1p20V_25C'],
    RUN_MAGIC_DRC=True,RUN_KLAYOUT_DRC=True,RUN_LVS=True)
cmd=['librelane','--manual-pdk','--pdk-root',os.environ['PDK_ROOT'],'--pdk','ihp-sg13cmos5l','--scl','sg13cmos5l_stdcell']
def launch(tag,args):
    out=P('onyx_top_config.json')
    out.write_text(json.dumps(cfg,indent=2)+'\n')
    print('Launching',tag,flush=True)
    subprocess.run(cmd+['--run-tag',tag]+args+[str(out)],check=True)
tag='onyx_'+str(int(time.time()))
launch(tag+'_probe',['--to','Yosys.Synthesis'])
root=P('runs')/(tag+'_probe')
nl=next(root.glob('*yosys-synthesis/onyx_top.nl.v'),None)
if not nl: nl=next(root.glob('final/nl/onyx_top.nl.v'))
names=re.findall(r'\b'+macro+r'\s+([^\s(]+)\s*\(',nl.read_text())
print('Synthesized SRAMs',names,flush=True)
if len(names)!=2: sys.exit('Expected two flattened SRAM instances. Inspect '+str(nl))
for k in list(m['instances']):
    matches=[n.lstrip(chr(92)) for n in names if n.endswith(k)]
    if len(matches)!=1: sys.exit('Check macro names manually')
    new=matches[0]
    m['instances'][new]=m['instances'].pop(k)
    cfg['PDN_MACRO_CONNECTIONS']=[new+s[len(k):] if s.startswith(k+' ') else s for s in cfg['PDN_MACRO_CONNECTIONS']]
launch(tag,[])
