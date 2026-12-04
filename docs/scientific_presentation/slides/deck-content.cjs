'use strict';

const title = (section, heading, sub, options = {}) => ({section, heading, sub, ...options});
const point = (heading, body, tone = '') => ({heading, body, tone});
const path = (wp, text) => ({wp, text});
const table = (heading, headers, rows, widths) => ({heading, headers, rows, widths});
const panel = (heading, chart, options = {}) => ({heading, chart, ...options});

module.exports = [
  title('Scientific defense', 'AETRON', 'Scientific Methodology, Algorithm Selection & Benchmark Evaluation', {
    cover: true,
    identity: ['A Mobile Fitness Tracking Application for Indoor and Outdoor Activities', 'Nguyen Duc Bao · ITITIU22238', 'Supervisor: Assoc. Prof. Vo Thi Luu Phuong', 'School of Computer Science and Engineering', 'International University · Vietnam National University Ho Chi Minh City'],
    takeaway: 'Frozen runtime 6579d87 · Physical validation pending',
  }),
  title('Research purpose', 'A fitness metric is a chain of evidence', 'How did scientific research determine which algorithms AETRON uses?', {
    flow: ['Sensor observations', 'State and motion estimates', 'Metric ownership', 'Saved and reconciled outcome'],
    points: [point('Problem', 'Walking, Running and Cycling share a phone, with different sensor support.'), point('Objective', 'Test each method where its inputs, labels and outputs are comparable.'), point('Evaluation', 'H1 GNSS · H2 motion · H3 outage recovery · H4 component effects')],
    links: [path('WP-01','Acquisition contract'),path('WP-14','Source ownership')],
    takeaway: 'The application must preserve unavailable and uncertain measurements.',
  }),
  title('Methodology', 'Each evidence tier answers a distinct question', 'Freeze dataset membership, reference, metric, tolerance and guardrails before selection.', {
    flow: ['Y · published', 'Y′ · reproduction', 'Z1 · component', 'Z2 · integration', 'Z3 · protected', 'F · physical'],
    points: [point('Comparison', 'Pair on the same estimand and preserve grouped support.'),point('Acceptance', 'Provisional screens only: 2 pp for accuracy/F1; 5% relative for RMSE/MAE.'),point('Current scope', 'Z3/G06 BLOCKED · F NOT TESTED','warn')],
    links: [path('WP-01','Input contract'),path('WP-03','Numerical parity')],
    takeaway: 'A passing numerical fixture establishes only its declared equivalence.',
  }),
  title('Selection overview', 'The baseline separates active, advisory and research paths', 'All decisions are bounded to their reviewed input and evidence tier.', {
    tables:[
      table('Active measurement and storage', ['WP','Method or contract'], [['01–06','Ingress · P01/P02 · heading EKF · GPS distance · S2 display'],['07–11','Forest Oak · shipped Xu with known failure · cadence / step length'],['12–16','Causal Auto-Pause · GNSS-first ownership · exact-ms metrics · custody']],[.23,.77]),
      table('Advisory and deferred', ['Role','Method or policy'], [['Advisory','iOS indoor/outdoor classifier'],['Deferred','Xu variants · IMM · open-loop PDR · native promotion'],['Deferred','New provenance envelope · active routing by IOD']],[.25,.75]),
    ],
    links:[path('WP-04','Heading EKF'),path('WP-07','Walking dispatch'),path('WP-13','Advisory seam')],
    takeaway:'Retain reviewed contracts; keep deployment and adoption gates visible.',
  }),
  title('GNSS · WP-02–04', 'NIS parity supports the innovation calculation', 'Piché Eq. (7) · 2D numerical fixture · absolute tolerance {{wp03-nis-tolerance}}', {
    panels:[panel('Fixed numerical reference','gnss-nis',{mode:'stats'})],
    points:[point('Formula','ν = z − h(x̂⁻)     ·     NIS = νᵀS⁻¹ν'),point('Runtime','Heading EKF uses (I − KH)P plus symmetry/clamp.'),point('Limit','Full Piché simulation and covariance calibration unresolved.','warn')],
    refs:['piche2016online','kalman1960filter'],links:[path('WP-03','AdaptiveGnssCorrectionEngine'),path('WP-04','ExtendedKalmanFilter')],
    takeaway:'KEEP scoped NIS math and the existing heading EKF baseline.',
  }),
  title('GNSS · WP-04–05', 'Recorded distance improves while position RMSE worsens', 'Three exposed cohorts · distinguish sampled position and saved route totals.', {
    panels:[panel('Common-position RMSE (m) ↓','gnss-position-rmse',{mode:'paired',limit:3,hide:['fixed alpha'],scale:18}),panel('Recorded route-total MAE (m) ↓','gnss-route-mae',{mode:'paired',limit:3,hide:['fixed alpha'],scale:72})],
    refs:['tuwien2026gnss','tuwien2025cycling','pedroam2026dataset'],links:[path('WP-04','Smoother'),path('WP-05','Accepted distance')],
    takeaway:'KEEP the baseline. H1 superiority remains DEFERRED.',
  }),
  title('Walking · WP-07', 'Forest Oak matches the author core on frozen bouts', 'CWT · acceleration magnitude · walking periods and step counts', {
    panels:[panel('Author-reference count parity','walking-count-parity',{mode:'stats',statsLimit:1}),panel('Derived standing-shake stress','walking-nuisance',{mode:'stats',choose:['adapter']})],
    points:[point('Scope','Count parity and adapter agreement. Physical counting accuracy remains open.')],
    refs:['straczkiewicz2023walking','straczkiewicz2023step'],links:[path('WP-07','Walking IMU adapter')],
    takeaway:'KEEP Forest Oak at the verified author-reference boundary.',
  }),
  title('Running · WP-08–09', 'Near-paper count accuracy does not guarantee adoption', 'Mean per-recording count accuracy · 25 exposed free-hand trials · Table 5 labels', {
    panels:[panel('Free-hand count accuracy (%) ↑','running-freehand',{mode:'bars',scale:100,choose:['published','paper','offline','shipping','stock','contrast','fixed cap'],limit:5})],
    points:[point('Ground truth','Trial 8: Table 5 uses {{wp08-reference-trial08-table5}}; workbook uses {{wp08-reference-trial08-workbook}}.'),point('Fixed cap','Constrained Group 3 Running MAE increases from {{wp09-run-mae-stock}} to {{wp09-run-mae-fixed}} steps.','warn')],
    refs:['xu2022step'],links:[path('WP-08','XuRunningStepDetector')],
    takeaway:'DEFER both variants. Fixed cap fails genuine-motion retention.',
  }),
  title('Negative controls · WP-08–09', 'A stationary-noise fix leaves shake false positives', 'Stationary fixture and real nuisance recordings cover different failure modes.', {
    panels:[panel('Stationary and nuisance controls','running-nuisance',{mode:'nuisance'})],
    points:[point('Baseline','Shipping Xu fails the seed-42 stationary fixture.','warn'),point('Noise contrast','Passed G04 screening guards. ShakeUnlock remains positive in {{wp09-nuisance-positive-contrast}} trials.'),point('Boundary','Original DePedo replay remains blocked.')],
    refs:['xu2022step','findling2014shakeunlock','reyesortiz2015hapt'],links:[path('WP-08','Shipping Xu detector')],
    takeaway:'FAIL the shipping stationary guard. DEFER nuisance-remediation adoption.',
  }),
  title('Gait metrics · WP-10–11', 'Cadence improves in ULISS; adaptive length is mixed', 'Renaudin spectral step/stride rule (Eq. 11) and length model (Eq. 8).', {
    panels:[panel('Cadence MAE (steps/min) ↓','cadence-mae',{mode:'paired',limit:1,scale:22}),panel('Per-step length MAE (cm) ↓','step-length-mae',{mode:'paired',limit:3,hide:['spectral'],scale:24})],
    points:[point('Support','ULISS: 1,502 strides, 6 tracks, 2 people. Walking and Running refits use LOSO.')],
    refs:['renaudin2012step','fu2023uliss','vezocnik2021sle','fukuchi2017public'],links:[path('WP-10','Cadence'),path('WP-11','Step length')],
    takeaway:'KEEP arithmetic and fallback scope. DEFER estimator changes.',
  }),
  title('Context · WP-13', 'Input availability determines what IOD comparisons mean', 'Macro-F1 on exposed profiles · CAP-ALSTM is a reduced-channel comparator.', {
    panels:[panel('Matched profile Macro-F1 (%) ↑','iod-profile',{mode:'paired',limit:3,scale:100}),panel('ADVIO app-only sensitivity (%)','iod-advio-sensitivity',{mode:'bars',scale:100,limit:2})],
    points:[point('ADVIO caveat','Full input assumes daytime and has no matched CAP comparison.')],
    refs:['bakirtzis2022ciod','harpmd2025dataset','cortes2018advio'],links:[path('WP-13','IOD advisory')],
    takeaway:'ADVISORY only. Native pressure freshness and timed doorways remain open.',
  }),
  title('Auto-Pause · WP-12', 'IMM raises STOP F1 and also increases false STOP epochs', '20,000 exposed diary-labeled STAGA epochs · legacy vs fixed causal IMM', {
    metricTable:{heading:'STOP detection and latency', charts:['staga-stop','staga-false-stops','staga-resume'], labels:['STOP epoch F1 (%) ↑','False STOP epochs ↓','Median matched resume (s) ↓']},
    points:[point('Compared resume events','Legacy: {{wp12-legacy-resume-n}}/81. IMM: {{wp12-imm-resume-n}}/81.'),point('Live timing','Oak 10 s publication conflicts with 3 s inactivity and 8 s watchdog policies.')],
    refs:['spang2022staga','spang2022classifier','blom1988imm'],links:[path('WP-12','Record ticker')],
    takeaway:'DEFER IMM replacement. Resume medians use different matched subsets.',
  }),
  title('Outage research · WP-14', 'Lower position error fails the joint outage screen', 'ULISS open-loop propagation · 27 matched gaps / 270 epochs · 280 offered.', {
    metricTable:{heading:'Paired errors and all-offered position support', charts:['outage-position','outage-distance','outage-coverage'], labels:['Relative position RMSE (m) ↓','Gap-distance MAE (m) ↓','Position support ↑']},
    points:[point('Boundary','Foot tracker scores relative east/north after inference. The shared-posterior claim remains open.')],
    refs:['fu2023uliss','rehman2020gnsspdr'],links:[path('WP-14','GNSS-first runtime')],
    takeaway:'H3 FAIL. H4 heading result KEEP in scope; system adoption DEFER.',
  }),
  title('Metrics · WP-15', 'Elapsed time and supported moving time serve different metrics', 'Exact milliseconds · explicit distance/time ownership · gross energy estimate', {
    flow:['Accepted metres','Exact active clock','Matched moving support','Availability and value'],
    points:[point('Elapsed rates','km/h = 3,600 × metres / active ms.'),point('Gross kcal','MET × kg × supported moving hours, using an eligible matched speed.'),point('Lookup and scope','{{wp15-compendium-codes}} codes · {{wp15-compendium-rows}} reference checks · {{wp15-compendium-lookup}} lookup points. Physiology unvalidated.')],
    refs:['herrmann2024compendium'],links:[path('WP-15','WorkoutMetricsCalculator')],
    takeaway:'An unavailable energy estimate can store a zero sentinel and display “—”.',
  }),
  title('Core engine · WP-14–16', 'Record preserves data ownership across local and cloud stages', 'The active path owns distance, evidence, and metric availability separately.', {
    flow:['GNSS / IMU','Record and finalizer','Isar archive','Raw sync and queue','Worker canonical result'],
    branch:{from:2,label:'Local Summary / History'},
    points:[point('Advisory','IOD supplies advice to Record.','advice'),point('Experimental','Open-loop PDR and IMM stay outside live dispatch.','experiment'),point('Deferred','Contradiction custody prototype and activation remain separate.','defer')],
    refs:['google2024polyline'],links:[path('WP-14','Record ownership'),path('WP-16','Persistence and worker')],
    takeaway:'Local archive and canonical selection are separate artifacts. Active provenance FAIL.',
  }),
  title('Regression · P6/P7', 'Host regression retains three failures and a provenance blocker', 'Retained Flutter, Deno and static analysis evidence at the frozen runtime.', {
    panels:[panel('Frozen host outcomes','p6-regressions',{mode:'stats'}),panel('Custody and worker checks','p6-canonical-custody',{mode:'stats',limit:4,statsLimit:5})],
    points:[point('Three Flutter failures','Shipping Xu stationary; two unavailable live iPhone database fixtures.','warn')],
    links:[path('WP-08','Stationary regression'),path('WP-16','Worker and custody')],
    takeaway:'Global G08 FAIL · physical P8 remains NOT TESTED.',
  }),
  title('Scientific findings', 'The hypotheses support bounded decisions', 'Original hypotheses and approved diagnostic estimands remain distinct.', {
    tables:[table('Hypothesis outcomes',['Hypothesis','Decision','Evidence boundary'],[
      ['H1 · GNSS','DEFER','Raw position RMSE lower; live route MAE lower. Estimands differ.'],
      ['H2 · STOP','DEFER','IMM improves epoch F1 while false epochs and matched resume delay worsen.'],
      ['H3 · outage','FAIL','Lower relative position RMSE with worse gap-distance MAE and less support.'],
      ['H4 · heading','KEEP scoped','Same support, lower pooled RMSE, adverse sessions remain. System/adoption DEFER.'],
    ],[.22,.19,.59])],
    links:[path('WP-04','H1 evidence'),path('WP-12','H2 evidence'),path('WP-14','H3/H4 evidence')],
    takeaway:'The exposed results support no protected population-level superiority claim.',
  }),
  title('Research conclusions', 'AETRON contributes a traceable measurement architecture', 'Selection follows measured trade-offs, scoped reproducibility, and product guardrails.', {
    points:[point('Contributions','Source-to-code trace, paired estimands, explicit availability and archive custody.'),point('Open engineering','Xu stationary · static GNSS drift · Auto-Pause timing · provenance.' ,'warn'),point('Open validation','Protected holdout empty · physical iPhone NOT TESTED · P9 and release gated.','warn')],
    links:[path('WP-01','Acquisition evidence'),path('WP-16','Reconciliation evidence')],
    takeaway:'The scientific record includes both reproducible successes and retained failures.',
  }),
  title('Appendix A · Selection', 'Work-package evidence and decisions', 'Acquisition, state, motion and timing · scope before selection.', { appendix:true, wpRange:[1,8] }),
  title('Appendix B · Selection', 'Context, metrics and custody work packages', 'False motion through result validation · scope before selection.', { appendix:true, wpRange:[9,16] }),
  title('Appendix C · Foundations', 'GNSS adaptation, parity and display geometry', 'Piché Eq. (7) · Kalman filter · Fritsch–Carlson Fig. 4d', {
    appendix:true,
    points:[point('NIS','ν = z − h(x̂⁻); S = H P⁻ Hᵀ + R; NIS = νᵀ S⁻¹ν.'),point('AETRON thresholds','Operational gates {{wp03-nis-nominal}} and {{wp03-nis-critical}}; engineering policy preserved separately from Piché.'),point('Display S2','Monotone shape construction; eligible knots preserved. Geometry adds zero saved metres.')],
    panels:[panel('Masked display position RMSE (m) ↓','gnss-s2-display',{mode:'table'})],
    refs:['piche2016online','kalman1960filter','fritsch1980pchip'],links:[path('WP-03','NIS implementation'),path('WP-06','S2 reconstruction')],
    takeaway:'Deterministic NIS and shape oracles use the registered 1e−10 absolute tolerance.',
  }),
  title('Appendix D · GNSS', 'Raw, Fixed Alpha and heading EKF trade off distinct errors', 'Full primary cohort values (m) · lower errors are favorable within each outcome.', {
    appendix:true,
    panels:[panel('Position: pooled common-epoch RMSE','gnss-position-rmse',{mode:'table',fixedAlpha:true}),panel('Distance: macro route-total MAE','gnss-route-mae',{mode:'table',fixedAlpha:true})],
    points:[point('Groups','10 Walking streams share 5 routes; 10 Cycling streams share 4 rides; 4 PedROAM spans share one acquisition.'),point('Care','SnapperGPS local manifest hash differs and contributes no primary H1 evidence.','warn')],
    refs:['tuwien2026gnss','tuwien2025cycling','pedroam2026dataset'],links:[path('WP-04','Position'),path('WP-05','Distance')],
  }),
  title('Appendix E · Gait math', 'Cadence and length depend on the sensor and reference', 'Renaudin Eq. 11 classifies a spectral peak as step or stride frequency. Eq. 8 gives model form.', {
    appendix:true,
    points:[point('Frequency','With a supported peak, fstep = fpeak or 2fpeak by the declared rule; cadence = 60 fstep.'),point('Linear form','L = h(afₛₜₑₚ + b) + c, with fₛₜₑₚ = cadence / 60.'),point('Evaluation','Compare LOSO per-step errors separately from fitted runtime coefficients and original total distance.')],
    refs:['renaudin2012step','fu2023uliss'],links:[path('WP-10','Cadence implementation'),path('WP-11','Length implementation')],
    registryMath:['WP-10','WP-11'],
  }),
  title('Appendix F · Runtime trace', 'Active hooks and research comparators remain identifiable', 'Selected immutable entry points from the implementation registry.', {
    appendix:true, implementationRows:['WP-01','WP-03','WP-04','WP-07','WP-08','WP-12','WP-13','WP-14','WP-15','WP-16'], refs:['piche2016online','xu2022step','herrmann2024compendium'],
  }),
  title('Appendix G · Reproduction', 'Inspect the accepted manifests before reproducing', 'Host commands require a clean pinned checkout, declared data and exact scope.', {
    appendix:true, reproductionRows:['WP-03','WP-08','WP-12','WP-14','WP-15','WP-16'],
    takeaway:'Commands are historical reproduction instructions. No new experiment was executed for this deck.',
  }),
  title('Appendix H · Gates', 'Original and adapted fixture outcomes remain separate', 'Reviewed deterministic replays preserve adverse outcomes and fixture identity.', {
    appendix:true,
    panels:[panel('Original / adapted engineering fixtures','p6-fixtures',{mode:'fixture',limit:3}),panel('Original / owned exact metrics','p6-exact-metrics',{mode:'fixture'})],
    links:[path('WP-16','Exact-ID acknowledgement')],
    takeaway:'Active EC-P6-03 remains FAIL. Hosted processing identity remains unverified.',
  }),
  title('Appendix I · Device', 'The iPhone protocol remains entirely untested', 'One identified physical iPhone · R01 Walking / R02 Running / R03 Cycling.', {
    appendix:true,physicalRows:true,
    points:[point('Simulator scope','One synthetic Walking workflow. No physical sensor, hosted save, or worker validation.')],
    takeaway:'Record signed install and Running eligibility. If pending, R02 remains observational.',
  }),
  title('Appendix J · References', 'Core scientific references and exact locators', 'Paper references and AETRON execution evidence are linked independently.', {
    appendix:true,citationList:['kalman1960filter','piche2016online','fritsch1980pchip','straczkiewicz2023walking','straczkiewicz2023step','xu2022step','renaudin2012step','blom1988imm'],
  }),
  title('Appendix K · References', 'Dataset, context and implementation references', 'Exact metadata and access restrictions accompany the shared registries.', {
    appendix:true,citationList:['tuwien2026gnss','tuwien2025cycling','pedroam2026dataset','bakirtzis2022ciod','harpmd2025dataset','cortes2018advio','fu2023uliss','herrmann2024compendium','google2024polyline'],
  }),
  title('Appendix L · Optional', 'Future work requires separate authorization', 'OPTIONAL · NOT IMPLEMENTED · NOT AUTHORIZED FOR AUTOMATIC ADOPTION', {
    appendix:true,
    points:[point('Measurement','Protected Running/Walking negatives, true gait retention, and high-rate stop labels.'),point('Sensors','GNSS static drift, aligned footage and source clocks, real iOS pressure freshness and delivery.'),point('Engineering','Release-compatible contradiction custody and scoped retry / rollback before activation.')],
    takeaway:'No future experiment or production change was executed for this presentation.',
  }),
];
