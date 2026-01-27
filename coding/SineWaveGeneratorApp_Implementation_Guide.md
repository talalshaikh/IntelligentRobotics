# Sine Wave Generator App - Implementation Guide

## Important Note
MATLAB App Designer `.mlapp` files are binary files that can only be created through MATLAB's GUI. This guide provides step-by-step instructions to create the app in App Designer, with all code ready to copy-paste.

---

## Step 1: Create New App in MATLAB App Designer

1. Open MATLAB
2. Type `appdesigner` in the command window or click **App Designer** in the Apps tab
3. Click **Blank App**
4. Save immediately as: `SineWaveGeneratorApp.mlapp`

---

## Step 2: Configure Main Figure

1. Select the **UIFigure** (the main window) in Component Browser
2. In the **Component Browser** properties panel:
   - **Name**: `UIFigure`
   - **Title**: `Sine Wave Generator`
   - **Position**: `[100, 100, 800, 700]`

---

## Step 3: Add UIAxes (Main Plot Area)

1. Drag **UIAxes** from Component Library onto the canvas
2. Position at top (占60% of height):
   - **Position**: `[50, 400, 700, 270]`
   - **Name**: `UIAxes`
3. In the axes properties:
   - **XLabel**: `Time (seconds)`
   - **YLabel**: `Amplitude`
   - **Title**: `Sine Wave`

---

## Step 4: Add Wave Parameters Panel

1. Drag **Panel** from Component Library
2. Configure panel:
   - **Position**: `[50, 250, 700, 130]`
   - **Title**: `Wave Parameters`

### Inside Wave Parameters Panel, add:

**Frequency Controls:**
1. **Label**: Text = `Frequency (Hz):`
   - Position: `[10, 85, 100, 22]`
2. **Slider**: Name = `FrequencySlider`
   - Position: `[120, 85, 350, 3]`
   - Limits: `[0.1, 100]`
   - Value: `5`
   - MajorTicks: `[0.1, 1, 10, 100]`
   - MinorTicks: `[]`
3. **Numeric Edit Field**: Name = `FrequencyEditField`
   - Position: `[490, 85, 80, 22]`
   - Value: `5`
   - Limits: `[0.1, 100]`
4. **Label**: Text = `Hz`
   - Position: `[580, 85, 30, 22]`

**Amplitude Controls:**
1. **Label**: Text = `Amplitude:`
   - Position: `[10, 50, 100, 22]`
2. **Slider**: Name = `AmplitudeSlider`
   - Position: `[120, 50, 350, 3]`
   - Limits: `[0.1, 10]`
   - Value: `1`
3. **Numeric Edit Field**: Name = `AmplitudeEditField`
   - Position: `[490, 50, 80, 22]`
   - Value: `1`
   - Limits: `[0.1, 10]`

**Phase Controls:**
1. **Label**: Text = `Phase (rad):`
   - Position: `[10, 15, 100, 22]`
2. **Slider**: Name = `PhaseSlider`
   - Position: `[120, 15, 350, 3]`
   - Limits: `[0, 6.2832]`  (0 to 2π)
   - Value: `0`
3. **Numeric Edit Field**: Name = `PhaseEditField`
   - Position: `[490, 15, 80, 22]`
   - Value: `0`
   - Limits: `[0, 6.2832]`
4. **Label**: Text = `rad`
   - Position: `[580, 15, 30, 22]`

---

## Step 5: Add Sampling Parameters Panel

1. Drag **Panel** from Component Library
2. Configure panel:
   - **Position**: `[50, 130, 700, 100]`
   - **Title**: `Sampling Parameters`

### Inside Sampling Parameters Panel, add:

**Duration:**
1. **Label**: Text = `Duration (s):`
   - Position: `[10, 50, 150, 22]`
2. **Numeric Edit Field**: Name = `DurationEditField`
   - Position: `[170, 50, 100, 22]`
   - Value: `2`
   - Limits: `[0.1, 10]`

**Sampling Frequency:**
1. **Label**: Text = `Sampling Frequency (Hz):`
   - Position: `[350, 50, 180, 22]`
2. **Numeric Edit Field**: Name = `SamplingFreqEditField`
   - Position: `[540, 50, 100, 22]`
   - Value: `1000`
   - Limits: `[100, 10000]`

**Nyquist Status:**
1. **Label**: Name = `NyquistLabel`
   - Position: `[10, 15, 630, 22]`
   - Text: `Nyquist criterion: Not checked`
   - FontColor: `[0, 0, 0]`

---

## Step 6: Add Actions Panel

1. Drag **Panel** from Component Library
2. Configure panel:
   - **Position**: `[50, 20, 700, 90]`
   - **Title**: `Actions`

### Inside Actions Panel, add:

**Auto-update Checkbox:**
1. **Check Box**: Name = `AutoUpdateCheckBox`
   - Position: `[10, 45, 200, 22]`
   - Text: `Auto-update on change`
   - Value: `true` (checked by default)

**Buttons:**
1. **Button**: Name = `GenerateButton`
   - Position: `[10, 10, 120, 30]`
   - Text: `Generate Wave`
   - BackgroundColor: `[0.3, 0.5, 0.9]` (blue)
   - FontColor: `[1, 1, 1]` (white)

2. **Button**: Name = `ExportButton`
   - Position: `[150, 10, 150, 30]`
   - Text: `Export to Workspace`

3. **Button**: Name = `SavePlotButton`
   - Position: `[320, 10, 120, 30]`
   - Text: `Save Plot`

---

## Step 7: Add App Properties

1. Switch to **Code View** in App Designer
2. Find the `properties (Access = private)` section
3. Add these properties:

```matlab
properties (Access = private)
    PlotLine        % Handle to the main plot line
    UpdatePending   % Flag for pending updates when auto-update is off
end
```

---

## Step 8: Add Callback Functions

Now add all the callback functions. I'll provide all the code in the next file.

---

## Step 9: Create Callbacks Using App Designer

For each component, right-click in Component Browser and add callbacks:

### Sliders (use ValueChangingFcn):
- FrequencySlider → Add ValueChangingFcn callback
- AmplitudeSlider → Add ValueChangingFcn callback
- PhaseSlider → Add ValueChangingFcn callback

### Edit Fields (use ValueChangedFcn):
- FrequencyEditField → Add ValueChangedFcn callback
- AmplitudeEditField → Add ValueChangedFcn callback
- PhaseEditField → Add ValueChangedFcn callback
- DurationEditField → Add ValueChangedFcn callback
- SamplingFreqEditField → Add ValueChangedFcn callback

### Buttons (use ButtonPushedFcn):
- GenerateButton → Add ButtonPushedFcn callback
- ExportButton → Add ButtonPushedFcn callback
- SavePlotButton → Add ButtonPushedFcn callback

### Checkbox (use ValueChangedFcn):
- AutoUpdateCheckBox → Add ValueChangedFcn callback

### App Node:
- Right-click **app node** (top of Component Browser) → Add StartupFcn callback

---

## Step 10: Paste Callback Code

After App Designer generates the callback stubs, paste the code from `SineWaveGeneratorApp_CallbackCode.m`

---

## Testing Checklist

After implementation, test:

- [ ] Initial plot displays on app startup
- [ ] Frequency slider updates plot in real-time
- [ ] Amplitude slider updates plot in real-time
- [ ] Phase slider updates plot in real-time
- [ ] Edit fields sync with sliders
- [ ] Sliders sync with edit fields
- [ ] Duration changes update plot
- [ ] Sampling frequency changes update plot
- [ ] Nyquist label turns red when fs < 2*freq
- [ ] Nyquist label turns green when fs > 2*freq
- [ ] Auto-update checkbox toggles real-time updates
- [ ] Generate button works when auto-update is off
- [ ] Export to Workspace creates t, y, sineParams variables
- [ ] Save Plot saves PNG files correctly
- [ ] Save Plot saves JPG files correctly
- [ ] Save Plot saves FIG files correctly

---

## Quick Start Summary

1. Open MATLAB → `appdesigner`
2. Create Blank App → Save as `SineWaveGeneratorApp.mlapp`
3. Follow Steps 2-6 to build UI layout
4. Add properties (Step 7)
5. Right-click components to add callbacks (Step 9)
6. Paste code from `SineWaveGeneratorApp_CallbackCode.m` into each callback
7. Save and run!
