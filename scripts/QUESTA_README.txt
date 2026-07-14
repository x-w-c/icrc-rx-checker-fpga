ICRC QuestaSim run notes
========================

Use this ASCII-only project path to avoid source file open errors:

  D:\Download\icrc_questa_sim

Batch simulation:

  run_questa_batch.bat

GUI simulation:

  open_questa_gui.bat

Manual commands:

  cd /d D:\Download\icrc_questa_sim
  D:\wuyiy\win64\vsim.exe -c -do scripts\run_questa.do

Expected simulation output:

  standard CRC-32 vector 123456789 passed: ICRC = 0xcbf43926
  RoCE-style invariant packet passed: ICRC = 0x78da7686
  corruption check passed: original=0x78da7686 corrupted=0x90cde627
  All ICRC simulations passed.

If QuestaSim prints:

  Unable to checkout a license.
  Invalid license environment.

then the source files and scripts are not the problem. Configure a valid
QuestaSim license first, for example LM_LICENSE_FILE or MGLS_LICENSE_FILE,
then rerun the script. This note does not cover license bypassing or patches.
