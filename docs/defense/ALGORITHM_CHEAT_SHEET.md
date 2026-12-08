# Algorithm cheat sheet

Start with [the authoritative algorithm table](../thesis/appendices/appC_parameters.tex) for sources, exact files, parameter provenance and evidence. All examples below are arithmetic illustrations, **not measured trials**. Current runtime is `3cbc33331e02c2c84625c2c75f2353250857e62f`.

## Walking GPS: estimate position and velocity on two axes

Each local east/north axis tracks position and velocity: x=[position, velocity]. Prediction uses F=[[1,dt],[0,1]] and covariance P-=F P Fᵀ+Q. The observation is position, H=[1,0]. K=P- Hᵀ/(H P- Hᵀ+R), then x=x-+K(z-H x-). Q=[[36,12],[12,4]] and R=reported accuracy² follow the audited Caramaschi mechanism. Aetron supplies causal metre projection, initialization and actual elapsed-time handling. Input is admitted coordinates/accuracy/time; output is a filtered point used for selected Walking segment distance.

Example: reported accuracy 5 m gives R=25 m²; accuracy 10 m gives R=100 m². Other things equal, the less precise observation is weighted less. This is not proof that device accuracy is a calibrated confidence interval. Sparse/rejected data can still produce severe distance undercount. Original initialization/executable equivalence remains unestablished.

## Running GPS: smooth observed speed, integrate once

Two second-order Butterworth stages smooth actual GNSS speed. For each stage, k=tan(π*min(0.1,0.4/dt)*dt), n=1/(1+√2*k+k²), b0=k²*n, a1=2*(k²-1)*n, a2=(1-√2*k+k²)*n. Then y=b0*x+2*b0*x_previous+b0*x_previous2-a1*y_previous-a2*y_previous2. A speed change >=3/3.6 m/s reseeds the stages. The published Biernacki cascade motivates the structure; these numeric coefficients/cutoff are engineering adaptations.

Output distance is Δd=filtered_speed*dt on an owned valid interval. A first seed adds no preceding interval; missing speed, pauses and rejected gaps reanchor. Example: accepted constant speed3 m/s at three one-second captures produces two intervals totaling6 m. Coordinates can support route preview without creating another distance total. Public independent Running accuracy remains unsupported.

## Cycling GPS and shared Haversine

The causal Lißner–Huber subset rejects reported speed>25 m/s or horizontal accuracy>50 m; inherited streaming/acquisition gates also apply. It does not reproduce offline Gaussian processing or the paper's complete trip pipeline. Example: a30 m/s reported bicycle fix fails this quality subset; rejection alone says nothing about total route accuracy.

For admitted Walking/Cycling coordinate legs, a=sin²(Δlatitude/2)+cos(latitude1)*cos(latitude2)*sin²(Δlongitude/2), then d=2r*atan2(√a,√(1-a)), with radians and inherited r=6,378,137 m. Identical admitted positions give zero coordinate leg distance. Running uses its speed integral instead. Cycling never adds pedometer distance.

## Native steps and supported fallback metres

The application consumes Android cumulative TYPE_STEP_COUNTER or Apple CMPedometer, retaining capture/receipt time and handling reset, lane and pause boundaries. It does not select the historical custom Oak/Xu detector. Native iOS captured metre spans take priority when valid; otherwise a supported activity step length can convert native increments. Both are never added for the same span. Delayed batches cannot retroactively credit a newly activated source.

Walking uses L=0.415H or0.413H from Pratama's population model with measured height in metres and the applicable coefficient category. Example: H=1.70 m with 0.415 gives L=0.7055 m;100 eligible increments imply70.55 m. Missing measured height/category cannot be silently replaced. This estimate is not individual ground truth.

Running uses the existing Aetron development fit of Renaudin's equation form: L=H*(0.3210564550962659*(cadence_spm/60)+0.7252540911327735)-1.680950042382748. Example: H=1.75 m and 180 spm gives approximately 1.2738 m/step. Runtime requires measured height 162.7–187.2 cm and observed native cadence 143–223 spm, or another explicitly supported native/personal source. The coefficients are **Aetron-fitted**, based on84 trials/28 people; they are not original Renaudin coefficients or validated phone accuracy. Optional Android calibration is tied to person/device/placement/gait and does not transfer to iOS. Unsupported inputs yield unavailable metres.

## Environment rules: distinguish evidence from certainty

The selected default computes magnetic magnitude means for ten actual consecutive1 Hz epochs and sample variance s²=Σ(mi-mean)²/9. It combines variation with real GPS quality/freshness. Variance threshold 5.586760182306787 µT² and accuracy 10 m come from exposed ADVIO venue development. Valid daylight>2000 lux can support Outdoor only with independent corroboration; conflicting, missing or stale inputs produce Uncertain. The IODetector/SUNS papers inspire cues, not these exact fitted thresholds.

Example: constant magnetic magnitude means have variance 0, but a missing GPS/corroboration channel does not automatically make the scene Outdoor. An indoor GPS outage alone does not prove Indoor. `TrackingEnvironment.detecting` is the Record representation of Uncertain. Output is an environmental label/reason, never distance. High abstention and false Indoor outcomes remain in the benchmark.

## Shared arbiter and exclusive ledger

The arbiter selects suitable fresh GPS, otherwise supported pedestrian fallback, otherwise Unavailable. Indoor tightens GPS quality to 18 m Walking/16 m Running while permitting strong valid GPS; Outdoor/Uncertain do not prohibit fallback. GPS freshness is 5 s. After losing support, two new admitted captures restore pedestrian GPS; old captures cannot be recycled by label jitter. These are engineering continuity rules, not paper-derived constants.

The ledger computes D=Σ owned credited intervals. Each credit needs correct owner, ordered capture/receipt times, finite nonnegative metres and no overlap with previous credit. Pauses and switches create new anchors; zero measurement and unavailable measurement remain different. Example: GPS owns[0,1] and fallback owns[1,2]; adding another credit for[0.5,1.5] is invalid. This verifies accounting, not the physical accuracy of either metre estimate.

## Admission and supporting metrics

D1 validates hard-invalid startup sensor values before stateful preprocessing, including the inherited80 m/s guard. H1 accepts a short sharp Walking turn only with displacement>2×reported accuracy; H2 removing the heading rule was rejected. A12 m displacement with 5 m reported accuracy satisfies the H1 displacement condition, but all other gates must still pass. The ratio is not a statistical guarantee.

Speed/pace display calculations use supported distance/time: speed_kmh=(distance_m/1000)/(duration_s/3600); pace_min_per_km=(duration_s/60)/(distance_m/1000), with runtime finite/availability guards. MET-based energy estimates and canonical parity are supporting behavior, not physiological validation. Follow [the code walkthrough](CODE_WALKTHROUGH.md) to distinguish route geometry, measurement support, metric computation and persistence.
