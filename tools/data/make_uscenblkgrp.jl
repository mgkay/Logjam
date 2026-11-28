# make_uscenblkgrp.jl -- Logjam's block-group table, `uscenblkgrp()` (data/uscenblkgrp.csv and data/uscenblkgrp.jls),
# made from the U.S. Census Bureau's files: Logjam's processing of the block-group data, so that a new Census release
# goes through the same steps (Logjam v0.3.2, PCV C2; MakePlan D2, D4 and D7, on the pattern of make_usplace.jl).
#
#   julia +1.12.6 --project=<repo> tools/data/make_uscenblkgrp.jl <raw-data directory> [<output directory>]
#                                                                 [--kk=<path of kk.csv>]
#
# INPUT, the one argument required: a directory holding the population file below and, in its subdirectory
# tiger2020_bg/, the 51 TIGER/Line zips below (none is committed; Logjam's copies are in makeLogjam/rawdata/). Each
# file's size and SHA-256 are checked before it is read; a file that differs is a stop. A new release is read by
# putting its files' names, sizes and SHA-256s in `INPUTS`. The URLs are where the Census publishes each file; the
# script makes no network call.
#   1. CenPop2020_Mean_BG.txt: U.S. Census Bureau, 2020 Centers of Population by Block Group (each block group's 2020
#      population and its mean center of population), comma-separated with a UTF-8 byte-order mark,
#        https://www2.census.gov/geo/docs/reference/cenpop2020/blkgrp/CenPop2020_Mean_BG.txt
#      10,583,505 bytes, SHA-256 e4a7ebbf07a8a8d846cea9d2daeb600dea50b1ec2d7703909e40d45c013cd63a.
#   2. tl_2020_<SS>_bg.zip, one for each of the 50 states and the District of Columbia: U.S. Census Bureau,
#      TIGER/Line Shapefiles 2020, Block Groups (vintage 2020: the block groups of the 2020 Census),
#        https://www2.census.gov/geo/tiger/TIGER2020/BG/tl_2020_<SS>_bg.zip
#      685,439,212 bytes in all, as v0.3.2's C0 downloaded them (makeLogjam/plans/v0_3_2/measurements/downloads.tsv):
#        file                  bytes  SHA-256
#        tl_2020_01_bg.zip  18267782  d340f6370e74b7dc66ca409ea5f03b8bb2bc68e345e96a01da33995b33a6ef01
#        tl_2020_02_bg.zip   6562581  fbed844d942740930b308fd239dba4368d214fa54b5433296222807dbefc3111
#        tl_2020_04_bg.zip  13191624  7de5eaf35cf3c35d04e200d9164874d034b7b21607e5af348c8130f30de40a0b
#        tl_2020_05_bg.zip  16832161  2afc6618afe19a6bbb6e4d27e236f7e7b528005522c11f57c105141822393916
#        tl_2020_06_bg.zip  51862487  4f26c1828b2039ab7a9e9046b0ab65786c0882e1243f71e074246812312d615c
#        tl_2020_08_bg.zip  13444145  2af4939c5813b1ac7dadebc10ed0be16810c7bcbe8a5b264eabe24daf8973d63
#        tl_2020_09_bg.zip   5591326  12b1790a7caa35727aa62c4603da62e38d2de18b165ac34778d8cf75b94f95d6
#        tl_2020_10_bg.zip   1787085  48fe4c7542072f19ad3b1c6e32e585ef2359d1d16f34889af1be268c052428a0
#        tl_2020_11_bg.zip    553687  87c924f482264b63a025751ca15f7a92052b21459a56f9e24d9550e19b54c986
#        tl_2020_12_bg.zip  21752261  da70de944f1dd89708bb7d813f29fd05a33dce9d628ec46de0faae15cd604331
#        tl_2020_13_bg.zip  23826141  874b044855606e45f854c6bd2467344fb4a7d2deb1d6b3af08ca0691a0ce0d27
#        tl_2020_15_bg.zip   2823963  2e5c75ce904b1542a48abd6790b2620b0b3ec82d4b7a9e3e3ca0316e5bcc1c96
#        tl_2020_16_bg.zip   7749531  e0b664d6d6638f485da628da5ce6ba2d4605ab8f01b629d240b69ac97805099b
#        tl_2020_17_bg.zip  17857392  e056695f5b8c7b6c4978b355e6ed6870aebb9eb55f2ff14973d65a354d14c88d
#        tl_2020_18_bg.zip  11798760  5234728890b8950be2754414ea089ee7bf84a7cb708f46e6c87f3a7444d37b11
#        tl_2020_19_bg.zip   7294921  d68c4b6ae4f9874c0b7102272fc5bdc4de5b98ea0f6f7f0b4e4cf198acf613c6
#        tl_2020_20_bg.zip   5411839  675ea1c0ea10354b0fa6b375cb9294fbf4cf4775bdcbee566d220f3b2916ac48
#        tl_2020_21_bg.zip  22361216  25c7d3ed381d9d93f3480ce5b53ce76ead38f425c025a2f0df867006dfa2fd1f
#        tl_2020_22_bg.zip  13501270  37257a6861f20eda40df28155e0aa7cd043f6c01a45d47d5c0c0c5c95190c2af
#        tl_2020_23_bg.zip   5304620  71ed586b740fffc77e15a68e3ba63b3e329ebb08af121c775a10e13d68a8e488
#        tl_2020_24_bg.zip   9466959  bf3f382aa58e0b402524c7e395653767874a0706e233184e2953761b01ac966b
#        tl_2020_25_bg.zip   8568969  95a31180844f3a4b1c9c0a50ea8a14ebbea7d3dd7792e64c19a8cecdd1f8605d
#        tl_2020_26_bg.zip   9988272  5a12b8138c59f45fd836cb1119990f6f2c8910497b31def30639224fc0020e26
#        tl_2020_27_bg.zip  12716482  f72600c86484528723c121a803a3e4a5e3d4b66d62950b642ce8f8f8d9f31a94
#        tl_2020_28_bg.zip  16032883  e3ab8ed271631344107c3f4411dc1a8700b6c41bea43f86a0768854da18932d6
#        tl_2020_29_bg.zip  18593729  8526cf4098d4dee77d862b658f2348006e5d7a36f8de3f7589a3aa47950dfe67
#        tl_2020_30_bg.zip  10527393  88cdd57e6a9bfde9764fc72bda825dd5829089f073805159ea6abaad0049ddcc
#        tl_2020_31_bg.zip   3918324  c80392445c22c63cbf4b3dda97e515d24802f96247a873a281c997f6b714633d
#        tl_2020_32_bg.zip   4780428  7423db4bc295a6902c85fe2a83d29d0e7fcdfbbd3ea0c624ab58eb043d4bc1b1
#        tl_2020_33_bg.zip   2941155  867c021ce392ae6ea4a3b6f3d9f70cfdafeb3b50cbab141b82aa0ca13604e41a
#        tl_2020_34_bg.zip  10753741  3ad3eaaaef92526ec7f34cc31512cb82c4e2848571bf003438ee7a71235ebf5c
#        tl_2020_35_bg.zip   7924881  1513fcaecf731b62b5e245c114bec1d78e67f21c0afb00b593f9f7629af28c83
#        tl_2020_36_bg.zip  17270635  172d285b03f5602a88c5f2332ce7bada4fdc96b0d24f0eb34e74e7db9221215a
#        tl_2020_37_bg.zip  31147133  179f5fa5af9299755914236a0220cc1c2d0b00e9266f594ae83640f6b240608d
#        tl_2020_38_bg.zip   2518629  f09283345be43a35c8c7cb387737a21cf0d6ff2d0fbbbd27a97a126a190277a0
#        tl_2020_39_bg.zip  18644814  58fd5d70443e3bd1c61ec5a35a6b9382d229828b79d75d6295f9ec5de07213c9
#        tl_2020_40_bg.zip  10531223  47b94ac857479622f17b7abbab5034c34b1bc54639c5c90323a827342838a662
#        tl_2020_41_bg.zip  16674171  48cf89b7dadf72b58fb7909b8029c7f58ffcae0b27c4f25244729a5e1cdef120
#        tl_2020_42_bg.zip  24030215  787b7bde025444c24bf01de3df4e513c4b5941f26b7180052e6ce48b12335cf3
#        tl_2020_44_bg.zip   1400182  63de01f4bfd532eff1fd8b114083e26ef638e0647bea38abdeb6f9e10cb76d5f
#        tl_2020_45_bg.zip  15123081  d8a048fd872dfe9770e750fd3ddfd013371fcae841d023134e278605b65acb2e
#        tl_2020_46_bg.zip   4699250  3a9498052b217aa2a41ff69e6bc052c1fd8081a70888f38402aaf7a01902d4d8
#        tl_2020_47_bg.zip  24777966  ef0b76c1898c9d1fbf012453d2e6b463c579fb45d358129c390ef4c385783425
#        tl_2020_48_bg.zip  48945324  c41e2e1da261d381fe87385640afc1230cbc7fb17e9e1d2a585c2e642ae23acb
#        tl_2020_49_bg.zip   8105934  f0eacaeeab611217af3b3677e1e8a489d86a1c0c3f7cb49d197345639e1df204
#        tl_2020_50_bg.zip   1710476  fa95eec9ab3df4ee0fd26f4eb2a0a2ec0e73cacb7a2137a12138c37b36df2074
#        tl_2020_51_bg.zip  26706776  e1fed6368ac3b38d2849d3a79680edac5aace7be91b4e8893be610c266373f97
#        tl_2020_53_bg.zip  16028527  beb540635bd434ba3981e319d3b1971e606357d1397177fa00e2c596d9a29b3f
#        tl_2020_54_bg.zip  14882639  6ed3abcff14ae4c24be92f0c8469cf01f870e5121dc1a8892d115e2b02c306f9
#        tl_2020_55_bg.zip  13519505  d030d6926abbebd8d0fbf21e8732d2cbfa5386485c4d7e08a7a14e61bd6e0465
#        tl_2020_56_bg.zip   4734724  9a638c29eae6eae05b23c5e6635fa8dba66dbd9f02ef1ad7575f7ca22a30399e
#      Only each zip's attribute table, the member tl_2020_<SS>_bg.dbf (dBASE III), is read: its STATEFP, GEOID, ALAND
#      and AWATER fields, the areas in square meters.
#   Not an input: kk.csv, the notebook's stack of the 51 dBASE tables (cell 37; in makeLogjam/rawdata/, 21,050,090
#   bytes, SHA-256 1f9b202ac3be0ec3e156d453ffeb4be6725bc48e65b6fa879c868d30c31dcf9c). With `--kk=<path>` the script
#   checks it as it checks an input and compares it with the stack it read, row for row: GEOID, ALAND and AWATER (the
#   files' integers) and each row's position. Any difference is a stop, reported with its row and column and never
#   resolved toward either side (MakePlan D4). The table is built from the zips whether or not kk.csv is given.
#
# THE STEPS, every step that made the table v0.3.1 ships (`git log data/uscenblkgrp.csv data/uscenblkgrp.jls`): the
# block-group cells of makeLogjam/notebooks/makeAggDemandData_good.ipynb (cells 35 to 44, section "Census Block
# Group"), then v0.2.8's and v0.2.9's changes to this table:
#   1. the population file read as CSV.jl reads it, the rows with STATEFP above 56 (Puerto Rico) dropped, and each
#      block group's GEOID the 12 digits of STATEFP * 10^10 + COUNTYFP * 10^7 + TRACTCE * 10 + BLKGRPCE (cell 35). No
#      GEOID repeats;
#   2. the 51 zips, in the order of the notebook's list (cell 36): each zip checked against its pin and its `.dbf`
#      member extracted, by name, to a temporary directory with p7zip_jll's 7-Zip (census_common.jl's `extracted`),
#      then read with the Base-Julia dBASE reader (census_common.jl's `dbffields`, v0.3.1's). The notebook downloaded
#      each zip and read its second member, the `.dbf`, with ZipFile and DBFTables; this script reads the pinned zip
#      and needs neither package. Every record's STATEFP is its file's and no GEOID repeats. The notebook saved the
#      stack as kk.csv (cell 37) and read it back (cell 38); this script keeps the stack in memory;
#   3. ALAND and AWATER, the files' integers, multiplied by `1/2589988`, square meters to square miles, as cell 38
#      does (`sqmeter2sqmile = 1/2589988`, then `df[!,:ALAND] *= sqmeter2sqmile`). Multiplying by the reciprocal is
#      not the same as dividing by 2589988: division differs in the last digit for 5,723 of the 239,780 ALAND values
#      and 2,483 of the AWATER values (MakePlan inventory risk 6; measured by v0.3.2's C2 builder);
#   4. the population file joined to the stack on GEOID (cell 39, an inner join, the population file on the left):
#      every block group of each side joins (asserted), and the codes are the population file's;
#   5. the columns `STFIP` (STATEFP), `COFIP` (COUNTYFP), `TRFIP` (TRACTCE), `BGFIP` (BLKGRPCE), `LAT` (LATITUDE),
#      `LON` (LONGITUDE), `POP` (POPULATION), `ALAND` and `AWATER` (cell 40). Cells 41, 42 and 44 write the CSV, read
#      it back and serialize what was read; the write step below does the same;
#   6. `LON` before `LAT` (v0.2.8, tools/migrate_census_lonfirst_v0_2_8.jl);
#   7. `ISCUS`, whether the block group's center of population lies in `CUS_LIMITS`, ((-125, -65), (24, 50)), bounds
#      included, appended as the last column (v0.2.9, tools/add_iscus_v0_2_9.jl; census_common.jl's `iscus`).
# The block groups of population 0 (1,343 in the 2020 files) are kept: no step drops them. This is the contrary case
# of make_uscentract.jl's step 5, which drops the tracts of population 0; v0.3.2 leaves both tables as they were
# shipped (MakePlan D3).
#
# THE ROW ORDER: the TIGER/Line files' order. The files in the order of the notebook's list (cell 36), which is
# ascending state code and is the order of the zips in `INPUTS`; within a file, its records in the file's own order,
# which is not GEOID order (the first three rows are Alabama's county 33, 19 and 73). The notebook's join gave its
# rows in this order, its right-hand frame's, as kk.csv and the committed table show. The script makes the order
# explicit: it asserts that the zips' state codes ascend, joins in the stack's order (`order = :right`), and asserts
# that the joined rows' GEOIDs are the stack's, row for row.
#
# OUTPUT, to the repository's data/ (or to <output directory>, for a trial run; every v0.3.2 run is to a scratch
# directory):
#   - uscenblkgrp.csv, written by CSV.jl's writer: LF line endings, each float in the shortest form that reads back as
#     itself, no time stamp, so every run gives the same bytes;
#   - uscenblkgrp.jls: the CSV read back with the column types below, serialized; the script asserts that it is the
#     table it built, value for value and column type for column type. Logjam reads the .jls.
# Prints each input's and each output's SHA-256 and size, the counts of the steps, and the run's time.
#
# Run at v0.3.2 (PCV C2, 2026-11-28; Julia 1.12.6, DataFrames 1.8.1, CSV 0.10.15), alone, to a scratch directory:
#   239,780 block groups of the states and DC in the population file (2,555 of Puerto Rico dropped) and in the 51
#   TIGER/Line files; all joined, in the files' order; 1,343 of population 0, kept;
#   uscenblkgrp.csv SHA-256 1862db721d6d8b544ea38fe380946dadad6b7edda9af75b948e4a3a559f32dce (239,780 rows,
#     17,984,663 bytes), byte for byte v0.3.1's data/uscenblkgrp.csv as git stores it (LF line endings; MakePlan D2);
#   uscenblkgrp.jls SHA-256 c3129b6d63c196864c0a0d05bc024eb7c525204fd993510b801381493ba42b0e (17,266,418 bytes),
#     `isequal` to v0.3.1's column by column, with the same element types (a .jls is not a byte-identity target);
#   11.1 s from the script's start, 11.3 s wall with Julia's start-up (makeLogjam/plans/v0_3_2/measurements/c2/).
#   With --kk=makeLogjam/rawdata/kk.csv, every one of its 239,780 rows equal to the stack, and the same two files.
#   On Julia 1.13.4 the same two files, byte for byte.

const T0 = time()
include(joinpath(@__DIR__, "census_common.jl"))

const REPO = abspath(joinpath(@__DIR__, "..", ".."))
const DATA = joinpath(REPO, "data")

# file => (bytes, SHA-256): the population file, then the TIGER/Line zips (in <raw-data directory>/tiger2020_bg/) in
# the order of the notebook's list (cell 36), which is the table's row order
const CENPOP, TIGERDIR = "CenPop2020_Mean_BG.txt", "tiger2020_bg"
const INPUTS = [
    CENPOP => (10_583_505, "e4a7ebbf07a8a8d846cea9d2daeb600dea50b1ec2d7703909e40d45c013cd63a"),
    "tl_2020_01_bg.zip" => (18_267_782, "d340f6370e74b7dc66ca409ea5f03b8bb2bc68e345e96a01da33995b33a6ef01"),
    "tl_2020_02_bg.zip" => (6_562_581, "fbed844d942740930b308fd239dba4368d214fa54b5433296222807dbefc3111"),
    "tl_2020_04_bg.zip" => (13_191_624, "7de5eaf35cf3c35d04e200d9164874d034b7b21607e5af348c8130f30de40a0b"),
    "tl_2020_05_bg.zip" => (16_832_161, "2afc6618afe19a6bbb6e4d27e236f7e7b528005522c11f57c105141822393916"),
    "tl_2020_06_bg.zip" => (51_862_487, "4f26c1828b2039ab7a9e9046b0ab65786c0882e1243f71e074246812312d615c"),
    "tl_2020_08_bg.zip" => (13_444_145, "2af4939c5813b1ac7dadebc10ed0be16810c7bcbe8a5b264eabe24daf8973d63"),
    "tl_2020_09_bg.zip" => (5_591_326, "12b1790a7caa35727aa62c4603da62e38d2de18b165ac34778d8cf75b94f95d6"),
    "tl_2020_10_bg.zip" => (1_787_085, "48fe4c7542072f19ad3b1c6e32e585ef2359d1d16f34889af1be268c052428a0"),
    "tl_2020_11_bg.zip" => (553_687, "87c924f482264b63a025751ca15f7a92052b21459a56f9e24d9550e19b54c986"),
    "tl_2020_12_bg.zip" => (21_752_261, "da70de944f1dd89708bb7d813f29fd05a33dce9d628ec46de0faae15cd604331"),
    "tl_2020_13_bg.zip" => (23_826_141, "874b044855606e45f854c6bd2467344fb4a7d2deb1d6b3af08ca0691a0ce0d27"),
    "tl_2020_15_bg.zip" => (2_823_963, "2e5c75ce904b1542a48abd6790b2620b0b3ec82d4b7a9e3e3ca0316e5bcc1c96"),
    "tl_2020_16_bg.zip" => (7_749_531, "e0b664d6d6638f485da628da5ce6ba2d4605ab8f01b629d240b69ac97805099b"),
    "tl_2020_17_bg.zip" => (17_857_392, "e056695f5b8c7b6c4978b355e6ed6870aebb9eb55f2ff14973d65a354d14c88d"),
    "tl_2020_18_bg.zip" => (11_798_760, "5234728890b8950be2754414ea089ee7bf84a7cb708f46e6c87f3a7444d37b11"),
    "tl_2020_19_bg.zip" => (7_294_921, "d68c4b6ae4f9874c0b7102272fc5bdc4de5b98ea0f6f7f0b4e4cf198acf613c6"),
    "tl_2020_20_bg.zip" => (5_411_839, "675ea1c0ea10354b0fa6b375cb9294fbf4cf4775bdcbee566d220f3b2916ac48"),
    "tl_2020_21_bg.zip" => (22_361_216, "25c7d3ed381d9d93f3480ce5b53ce76ead38f425c025a2f0df867006dfa2fd1f"),
    "tl_2020_22_bg.zip" => (13_501_270, "37257a6861f20eda40df28155e0aa7cd043f6c01a45d47d5c0c0c5c95190c2af"),
    "tl_2020_23_bg.zip" => (5_304_620, "71ed586b740fffc77e15a68e3ba63b3e329ebb08af121c775a10e13d68a8e488"),
    "tl_2020_24_bg.zip" => (9_466_959, "bf3f382aa58e0b402524c7e395653767874a0706e233184e2953761b01ac966b"),
    "tl_2020_25_bg.zip" => (8_568_969, "95a31180844f3a4b1c9c0a50ea8a14ebbea7d3dd7792e64c19a8cecdd1f8605d"),
    "tl_2020_26_bg.zip" => (9_988_272, "5a12b8138c59f45fd836cb1119990f6f2c8910497b31def30639224fc0020e26"),
    "tl_2020_27_bg.zip" => (12_716_482, "f72600c86484528723c121a803a3e4a5e3d4b66d62950b642ce8f8f8d9f31a94"),
    "tl_2020_28_bg.zip" => (16_032_883, "e3ab8ed271631344107c3f4411dc1a8700b6c41bea43f86a0768854da18932d6"),
    "tl_2020_29_bg.zip" => (18_593_729, "8526cf4098d4dee77d862b658f2348006e5d7a36f8de3f7589a3aa47950dfe67"),
    "tl_2020_30_bg.zip" => (10_527_393, "88cdd57e6a9bfde9764fc72bda825dd5829089f073805159ea6abaad0049ddcc"),
    "tl_2020_31_bg.zip" => (3_918_324, "c80392445c22c63cbf4b3dda97e515d24802f96247a873a281c997f6b714633d"),
    "tl_2020_32_bg.zip" => (4_780_428, "7423db4bc295a6902c85fe2a83d29d0e7fcdfbbd3ea0c624ab58eb043d4bc1b1"),
    "tl_2020_33_bg.zip" => (2_941_155, "867c021ce392ae6ea4a3b6f3d9f70cfdafeb3b50cbab141b82aa0ca13604e41a"),
    "tl_2020_34_bg.zip" => (10_753_741, "3ad3eaaaef92526ec7f34cc31512cb82c4e2848571bf003438ee7a71235ebf5c"),
    "tl_2020_35_bg.zip" => (7_924_881, "1513fcaecf731b62b5e245c114bec1d78e67f21c0afb00b593f9f7629af28c83"),
    "tl_2020_36_bg.zip" => (17_270_635, "172d285b03f5602a88c5f2332ce7bada4fdc96b0d24f0eb34e74e7db9221215a"),
    "tl_2020_37_bg.zip" => (31_147_133, "179f5fa5af9299755914236a0220cc1c2d0b00e9266f594ae83640f6b240608d"),
    "tl_2020_38_bg.zip" => (2_518_629, "f09283345be43a35c8c7cb387737a21cf0d6ff2d0fbbbd27a97a126a190277a0"),
    "tl_2020_39_bg.zip" => (18_644_814, "58fd5d70443e3bd1c61ec5a35a6b9382d229828b79d75d6295f9ec5de07213c9"),
    "tl_2020_40_bg.zip" => (10_531_223, "47b94ac857479622f17b7abbab5034c34b1bc54639c5c90323a827342838a662"),
    "tl_2020_41_bg.zip" => (16_674_171, "48cf89b7dadf72b58fb7909b8029c7f58ffcae0b27c4f25244729a5e1cdef120"),
    "tl_2020_42_bg.zip" => (24_030_215, "787b7bde025444c24bf01de3df4e513c4b5941f26b7180052e6ce48b12335cf3"),
    "tl_2020_44_bg.zip" => (1_400_182, "63de01f4bfd532eff1fd8b114083e26ef638e0647bea38abdeb6f9e10cb76d5f"),
    "tl_2020_45_bg.zip" => (15_123_081, "d8a048fd872dfe9770e750fd3ddfd013371fcae841d023134e278605b65acb2e"),
    "tl_2020_46_bg.zip" => (4_699_250, "3a9498052b217aa2a41ff69e6bc052c1fd8081a70888f38402aaf7a01902d4d8"),
    "tl_2020_47_bg.zip" => (24_777_966, "ef0b76c1898c9d1fbf012453d2e6b463c579fb45d358129c390ef4c385783425"),
    "tl_2020_48_bg.zip" => (48_945_324, "c41e2e1da261d381fe87385640afc1230cbc7fb17e9e1d2a585c2e642ae23acb"),
    "tl_2020_49_bg.zip" => (8_105_934, "f0eacaeeab611217af3b3677e1e8a489d86a1c0c3f7cb49d197345639e1df204"),
    "tl_2020_50_bg.zip" => (1_710_476, "fa95eec9ab3df4ee0fd26f4eb2a0a2ec0e73cacb7a2137a12138c37b36df2074"),
    "tl_2020_51_bg.zip" => (26_706_776, "e1fed6368ac3b38d2849d3a79680edac5aace7be91b4e8893be610c266373f97"),
    "tl_2020_53_bg.zip" => (16_028_527, "beb540635bd434ba3981e319d3b1971e606357d1397177fa00e2c596d9a29b3f"),
    "tl_2020_54_bg.zip" => (14_882_639, "6ed3abcff14ae4c24be92f0c8469cf01f870e5121dc1a8892d115e2b02c306f9"),
    "tl_2020_55_bg.zip" => (13_519_505, "d030d6926abbebd8d0fbf21e8732d2cbfa5386485c4d7e08a7a14e61bd6e0465"),
    "tl_2020_56_bg.zip" => (4_734_724, "9a638c29eae6eae05b23c5e6635fa8dba66dbd9f02ef1ad7575f7ca22a30399e"),
]

# kk.csv, the notebook's stack (cell 37): checked as an input is, when `--kk` names it
const KK = (21_050_090, "1f9b202ac3be0ec3e156d453ffeb4be6725bc48e65b6fa879c868d30c31dcf9c")

# square meters to square miles, as cell 38 writes it
const SQMETER2SQMILE = 1/2589988

# the columns of the table and their element types, as v0.3.1's .jls has them
# (makeLogjam/plans/v0_3_2/measurements/jls-types.tsv)
const COLUMNS = ["STFIP" => Int64, "COFIP" => Int64, "TRFIP" => Int64, "BGFIP" => Int64, "LON" => Float64,
                 "LAT" => Float64, "POP" => Int64, "ALAND" => Float64, "AWATER" => Float64, "ISCUS" => Bool]

# the stack against kk.csv, row for row: GEOID, ALAND and AWATER, and so each row's position
function kkcheck(path, geoid, aland, awater)
    checked(path, KK...)
    kk = CSV.File(path; select = [:GEOID, :ALAND, :AWATER], strict = true,
                  types = Dict(:GEOID => String, :ALAND => Int64, :AWATER => Int64))
    length(kk) == length(geoid) || error("STOP: $path has $(length(kk)) rows, the TIGER/Line files $(length(geoid))")
    cols = (("GEOID", kk.GEOID, geoid), ("ALAND", kk.ALAND, aland), ("AWATER", kk.AWATER, awater))
    r = findfirst(i -> any(c -> !isequal(c[2][i], c[3][i]), cols), 1:length(geoid))
    if r !== nothing
        c = first(filter(c -> !isequal(c[2][r], c[3][r]), cols))
        error("STOP: $path differs from the TIGER/Line files at row $r, column $(c[1]): ",
              repr(c[2][r]), " in ", basename(path), ", ", repr(c[3][r]), " in the files")
    end
    println(basename(path), ": every one of its ", length(kk), " rows equal to the TIGER/Line stack (GEOID, ALAND, ",
            "AWATER, position)")
end

function build(dir; kk = nothing)
    pins = Dict(INPUTS)

    # 1. the population file (cell 35)
    df2 = DataFrame(CSV.File(checked(joinpath(dir, CENPOP), pins[CENPOP]...)))
    nterr = drop_territories!(df2, :STATEFP)
    df2.GEOID = string.(df2.STATEFP*10^10 + df2.COUNTYFP*10^7 + df2.TRACTCE*10 + df2.BLKGRPCE, pad = 12)
    allunique(df2.GEOID) || error("the population file repeats a GEOID")
    println("population file: ", nrow(df2), " block groups of the states and DC; ", nterr, " of Puerto Rico dropped")

    # 2. the TIGER/Line tables, in the order of the notebook's list (cell 36)
    codes, geoid, aland, awater = String[], String[], Int64[], Int64[]
    mktempdir() do tmp
        for (name, (bytes, sha)) in INPUTS[2:end]
            m = match(r"^tl_2020_(\d{2})_bg\.zip$", name)
            m === nothing && error("$name is not a TIGER/Line 2020 block-group zip")
            code = m[1]
            f = extracted(joinpath(dir, TIGERDIR, name), bytes, sha, "tl_2020_$(code)_bg.dbf", tmp)
            d, n = dbffields(read(f), f, ("STATEFP", "GEOID", "ALAND", "AWATER"))
            all(==(code), d["STATEFP"]) || error("$name: a record's STATEFP is not $code")
            push!(codes, code)
            append!(geoid, d["GEOID"])
            append!(aland, parse.(Int64, d["ALAND"]))
            append!(awater, parse.(Int64, d["AWATER"]))
            rm(f)
        end
    end
    all(i -> codes[i] < codes[i+1], 1:length(codes)-1) || error("the zips' state codes do not ascend: $codes")
    allunique(geoid) || error("the TIGER/Line files repeat a GEOID")
    println("TIGER/Line: ", length(geoid), " block groups in ", length(codes), " files")
    kk === nothing || kkcheck(kk, geoid, aland, awater)

    # 3. the areas in square miles (cell 38)
    df = DataFrame(GEOID = geoid, ALAND = aland * SQMETER2SQMILE, AWATER = awater * SQMETER2SQMILE)

    # 4. the join, in the stack's order (cell 39)
    dfk = innerjoin(df2, df, on = :GEOID, order = :right)
    nrow(dfk) == nrow(df2) || error("$(nrow(df2) - nrow(dfk)) block groups of $CENPOP do not join the TIGER/Line files")
    dfk.GEOID == geoid || error("the joined rows are not the TIGER/Line files' rows in their order")

    # 5. the columns (cell 40)
    df3 = select(dfk, :STATEFP => :STFIP, :COUNTYFP => :COFIP, :TRACTCE => :TRFIP, :BLKGRPCE => :BGFIP,
                 :LATITUDE => :LAT, :LONGITUDE => :LON, :POPULATION => :POP, :ALAND, :AWATER)
    println("joined: ", nrow(df3), " block groups, in the TIGER/Line files' order; ", count(==(0), df3.POP),
            " of population 0, kept")

    # 6. v0.2.8: LON before LAT; 7. v0.2.9: ISCUS, the last column
    df3.ISCUS = iscus(df3.LON, df3.LAT)
    select!(df3, first.(COLUMNS))
    checkschema(df3, COLUMNS, "the table")
    return df3
end

function main(dir, out = DATA; kk = nothing)
    runinfo()
    isdir(dir) || error("no directory $dir")
    isdir(out) || mkpath(out)
    df = build(dir; kk)
    writetable(df, COLUMNS, out, "uscenblkgrp")
    println("time: ", round(time() - T0; digits = 1), " s")
    return nothing
end

let kkargs = filter(a -> startswith(a, "--kk="), ARGS), args = filter(a -> !startswith(a, "--kk="), ARGS)
    (length(args) in (1, 2) && length(kkargs) <= 1) ||
        error("usage: make_uscenblkgrp.jl <raw-data directory> [<output directory>] [--kk=<path of kk.csv>]")
    main(args...; kk = isempty(kkargs) ? nothing : chopprefix(only(kkargs), "--kk="))
end
