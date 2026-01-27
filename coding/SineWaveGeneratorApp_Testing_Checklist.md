# Sine Wave Generator App - Testing Checklist

## Pre-Implementation Verification

- [ ] MATLAB App Designer installed and accessible
- [ ] Implementation Guide reviewed
- [ ] Complete Code file ready for copy-paste
- [ ] Understanding of UI component layout

---

## Phase 1: UI Creation

### Main Window
- [ ] UIFigure created with title "Sine Wave Generator"
- [ ] Window size: 800×700 pixels
- [ ] UIAxes added at top (60% height)
- [ ] Axes labeled: X="Time (seconds)", Y="Amplitude"

### Wave Parameters Panel
- [ ] Panel created with title "Wave Parameters"
- [ ] Frequency slider (0.1-100 Hz) + editfield + label
- [ ] Amplitude slider (0.1-10) + editfield
- [ ] Phase slider (0-2π rad) + editfield + label
- [ ] All default values set correctly (5, 1, 0)

### Sampling Parameters Panel
- [ ] Panel created with title "Sampling Parameters"
- [ ] Duration editfield (default: 2s)
- [ ] Sampling Frequency editfield (default: 1000 Hz)
- [ ] Nyquist status label added

### Actions Panel
- [ ] Panel created with title "Actions"
- [ ] Auto-update checkbox (default: checked)
- [ ] Generate button added
- [ ] Export to Workspace button added
- [ ] Save Plot button added
- [ ] Reset button added (optional)

---

## Phase 2: Code Implementation

### Properties
- [ ] All 6 properties added to `properties (Access = private)`
- [ ] PlotLine, UpdatePending, LastUpdateTime, SuppressCallbacks, Defaults, MaxPlotPoints

### Callbacks Created
- [ ] startupFcn added via app node right-click
- [ ] 3 slider ValueChangingFcn callbacks created
- [ ] 5 editfield ValueChangedFcn callbacks created
- [ ] 4-5 button ButtonPushedFcn callbacks created
- [ ] 1 checkbox ValueChangedFcn callback created

### Code Pasted
- [ ] startupFcn code pasted and compiles
- [ ] updateWaveform() helper method added
- [ ] applyDefaults() helper method added
- [ ] All slider callbacks pasted
- [ ] All editfield callbacks pasted
- [ ] All button callbacks pasted
- [ ] Checkbox callback pasted

### Compilation
- [ ] App saves without errors
- [ ] No red underlines in code view
- [ ] All component names match code references

---

## Phase 3: Functional Testing

### Initial Startup
- [ ] App launches without errors
- [ ] Initial sine wave displays automatically
- [ ] Default parameters visible (f=5 Hz, A=1, φ=0, dur=2s, fs=1000 Hz)
- [ ] Nyquist status shows green "✓ Nyquist criterion satisfied"
- [ ] Title shows correct parameters

### Frequency Control
- [ ] Frequency slider moves smoothly
- [ ] Plot updates in real-time while dragging (if auto-update ON)
- [ ] EditField syncs with slider value
- [ ] Typing in editfield updates slider
- [ ] Plot updates when editfield value committed
- [ ] Waveform frequency visibly changes

### Amplitude Control
- [ ] Amplitude slider moves smoothly
- [ ] Plot updates in real-time while dragging
- [ ] EditField syncs with slider value
- [ ] Typing in editfield updates slider
- [ ] Y-axis limits scale with amplitude
- [ ] Waveform amplitude visibly changes

### Phase Control
- [ ] Phase slider moves smoothly (0 to 2π)
- [ ] Plot updates in real-time while dragging
- [ ] EditField syncs with slider value
- [ ] Typing in editfield updates slider
- [ ] Waveform phase shift visible

### Duration Control
- [ ] Duration editfield accepts values (0.1-10s)
- [ ] Plot updates when value changed
- [ ] X-axis limits update to match duration
- [ ] Waveform extends/contracts along time axis

### Sampling Frequency Control
- [ ] Sampling frequency editfield accepts values (100-10000 Hz)
- [ ] Plot updates when value changed
- [ ] Higher fs shows more samples (denser plot)
- [ ] Lower fs shows fewer samples

---

## Phase 4: Validation Testing

### Nyquist Criterion
- [ ] Set fs = 1000 Hz, freq = 100 Hz → Green checkmark (valid)
- [ ] Set fs = 1000 Hz, freq = 500 Hz → Green checkmark (valid, fs > 2×freq)
- [ ] Set fs = 1000 Hz, freq = 600 Hz → Red warning (aliasing, fs < 2×freq)
- [ ] Warning message is clear and informative
- [ ] Plot still generates with warning (educational mode)

### Edge Cases - Low N
- [ ] Set duration = 0.001s, fs = 100 Hz → Shows "Duration too short" error
- [ ] Error is user-friendly
- [ ] Plot doesn't crash, previous plot remains

### Edge Cases - Invalid Input
- [ ] Try negative frequency → Editfield rejects or shows error
- [ ] Try zero amplitude → Editfield rejects or shows error
- [ ] Try zero duration → Shows error
- [ ] Try zero sampling frequency → Shows error

### Edge Cases - Large N
- [ ] Set duration = 10s, fs = 10000 Hz → 100k samples
- [ ] Live updates still responsive (downsampled to 10k)
- [ ] Final plot shows high resolution
- [ ] No UI freezing or lag

---

## Phase 5: Performance Testing

### Debouncing
- [ ] Rapidly drag frequency slider
- [ ] UI remains responsive
- [ ] Updates cap at ~30 FPS
- [ ] No visible lag or stuttering
- [ ] LastUpdateTime properly initialized

### Re-entrancy Protection
- [ ] Rapidly change multiple sliders simultaneously
- [ ] No errors or crashes
- [ ] UpdatePending flag prevents overlapping updates
- [ ] Plot updates cleanly

### Recursion Protection
- [ ] Change slider value
- [ ] Verify editfield updates without error
- [ ] Change editfield value
- [ ] Verify slider updates without error
- [ ] No infinite loops detected
- [ ] SuppressCallbacks flag works

### Downsampling
- [ ] Create high-resolution waveform (N > 20k)
- [ ] Drag slider → Live updates are smooth (downsampled)
- [ ] Release slider / click Generate → Full resolution displayed
- [ ] No performance degradation

---

## Phase 6: Feature Testing

### Auto-Update Checkbox
- [ ] Auto-update ON: Sliders update plot in real-time ✓
- [ ] Auto-update ON: Editfields update plot on commit ✓
- [ ] Auto-update OFF: Sliders don't update plot ✓
- [ ] Auto-update OFF: Editfields don't update plot ✓
- [ ] Auto-update OFF: Generate button still works ✓
- [ ] Toggling checkbox updates immediately if changes pending

### Generate Button
- [ ] Click Generate with auto-update OFF → Plot updates
- [ ] Click Generate with auto-update ON → Plot updates (full res)
- [ ] Generate always uses full resolution (not downsampled)
- [ ] Button provides visual feedback on click

### Export to Workspace
- [ ] Click Export button
- [ ] Success dialog appears
- [ ] Check MATLAB workspace: `t` variable exists
- [ ] Check MATLAB workspace: `y` variable exists
- [ ] Check MATLAB workspace: `sineParams` struct exists
- [ ] `sineParams` contains all 6 fields
- [ ] Verify: `length(t) == length(y)`
- [ ] Verify: `plot(t, y)` in command window reproduces waveform
- [ ] Export uses full resolution (check N in sineParams)

### Save Plot
- [ ] Click Save Plot button
- [ ] File dialog appears
- [ ] Save as PNG → File created successfully
- [ ] Open PNG → Image quality is good (300 DPI)
- [ ] Save as JPG → File created successfully
- [ ] Save as FIG → File created successfully
- [ ] Open FIG in MATLAB → Axes and plot reproduced correctly
- [ ] Success dialog shows file path

### Reset Button (if implemented)
- [ ] Change all parameters from defaults
- [ ] Click Reset button
- [ ] All parameters return to defaults (f=5, A=1, φ=0, dur=2, fs=1000)
- [ ] Sliders sync to defaults
- [ ] Plot updates to default waveform
- [ ] Status message confirms reset

---

## Phase 7: Integration Testing

### Workflow 1: Interactive Exploration
1. [ ] Launch app
2. [ ] Drag frequency slider from 5 to 50 Hz → smooth real-time updates
3. [ ] Drag amplitude slider from 1 to 5 → Y-axis rescales
4. [ ] Drag phase slider from 0 to π → waveform shifts
5. [ ] Export to workspace → verify variables
6. [ ] Plot in command window: `figure; plot(t, y)` → matches app

### Workflow 2: Precise Parameter Entry
1. [ ] Turn auto-update OFF
2. [ ] Enter freq = 7.5 Hz in editfield
3. [ ] Enter amp = 2.5 in editfield
4. [ ] Enter phase = 1.57 (π/2) in editfield
5. [ ] Enter duration = 5s
6. [ ] Enter fs = 2000 Hz
7. [ ] Click Generate → Plot updates with exact parameters
8. [ ] Verify title shows correct values

### Workflow 3: Aliasing Demonstration
1. [ ] Set fs = 1000 Hz
2. [ ] Set freq = 100 Hz → Green checkmark
3. [ ] Slowly increase freq to 400 Hz → Still green
4. [ ] Increase freq to 501 Hz → RED warning appears
5. [ ] Continue to 700 Hz → Aliasing visible in plot
6. [ ] Demonstrates educational value

### Workflow 4: High Resolution Export
1. [ ] Set duration = 10s
2. [ ] Set fs = 10000 Hz (100k samples)
3. [ ] Sliders still responsive (downsampled preview)
4. [ ] Click Export
5. [ ] Check workspace: `length(t)` should be ~100,000
6. [ ] Verify full resolution exported

---

## Phase 8: Error Handling

### Graceful Degradation
- [ ] Disconnect from MATLAB path → App still functions
- [ ] Invalid file path for save → Error message shown
- [ ] Workspace export when workspace locked → Error handled
- [ ] Extreme parameter values → Validation prevents errors

### Error Messages
- [ ] All error messages are user-friendly (no stack traces)
- [ ] All uialert dialogs have appropriate icons
- [ ] Error messages provide actionable guidance
- [ ] Success messages confirm operations

---

## Phase 9: UI/UX Polish

### Visual Appearance
- [ ] All panels have clear titles
- [ ] All controls are properly aligned
- [ ] Fonts are readable
- [ ] Colors are appropriate (green for OK, red for warning)
- [ ] No overlapping components
- [ ] Consistent spacing between elements

### Usability
- [ ] Tab order is logical (freq → amp → phase → duration → fs)
- [ ] Tooltips provide helpful information (optional)
- [ ] Status messages are clear
- [ ] Plot is always visible
- [ ] Controls are easily accessible

### Responsiveness
- [ ] Window resizes gracefully (if using layout manager)
- [ ] Components remain visible at different window sizes
- [ ] Plot axes maintain aspect ratio

---

## Phase 10: Cross-Platform Testing (if applicable)

### Windows
- [ ] App launches correctly
- [ ] All features work
- [ ] File save dialog works
- [ ] Exported files open correctly

### macOS
- [ ] App launches correctly
- [ ] All features work
- [ ] File save dialog works
- [ ] Exported files open correctly

### Linux
- [ ] App launches correctly
- [ ] All features work
- [ ] File save dialog works
- [ ] Exported files open correctly

---

## Final Verification

### Code Quality
- [ ] No warnings in App Designer
- [ ] Code is well-commented
- [ ] Variable names are descriptive
- [ ] No magic numbers (constants defined)
- [ ] DRY principle followed

### Performance
- [ ] App startup: < 2 seconds
- [ ] Slider response: < 33ms (30 FPS)
- [ ] Button click response: < 500ms
- [ ] Export operation: < 2 seconds for 100k samples
- [ ] Save plot: < 1 second

### Documentation
- [ ] Implementation guide is complete
- [ ] Code file has usage notes
- [ ] Review summary documents process
- [ ] All files saved in correct location

---

## Sign-Off

### Pre-Deployment Checklist
- [ ] All Phase 1-10 tests passed
- [ ] No critical bugs identified
- [ ] Performance meets targets
- [ ] User experience is smooth
- [ ] Documentation is complete

### Deployment Ready
- [ ] App packaged (if distributing)
- [ ] Installation instructions provided
- [ ] User guide created (optional)
- [ ] Known issues documented (if any)

---

## Test Results Summary

**Date**: _______________
**Tester**: _______________
**MATLAB Version**: _______________
**Platform**: _______________

**Total Tests**: ___ / ___
**Passed**: ___
**Failed**: ___
**Blocked**: ___

**Critical Issues**: _______________
**Minor Issues**: _______________

**Ready for Production**: ☐ Yes  ☐ No  ☐ With Caveats

**Notes**:
_______________________________________________________________________________
_______________________________________________________________________________
_______________________________________________________________________________

---

## Appendix: Performance Benchmarks

Record actual performance metrics:

| Test | Target | Actual | Pass/Fail |
|------|--------|--------|-----------|
| App Startup | < 2s | ___ | ___ |
| Slider Update (live) | ~30 FPS | ___ | ___ |
| Generate Button | < 500ms | ___ | ___ |
| Export (10k samples) | < 1s | ___ | ___ |
| Export (100k samples) | < 2s | ___ | ___ |
| Save PNG | < 1s | ___ | ___ |
| Save FIG | < 1s | ___ | ___ |

---

## Regression Testing (Future Updates)

Use this checklist for future modifications:

- [ ] Core functionality unchanged
- [ ] New features don't break existing features
- [ ] Performance not degraded
- [ ] All original tests still pass
- [ ] New tests added for new features
