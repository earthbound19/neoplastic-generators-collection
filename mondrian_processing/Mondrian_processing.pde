// DESCRIPTION
// Ported from p5js (OpenProcessing sketch 381152) by Queen Bee Art to desktop Processing: https://www.openprocessing.org/sketch/381152/
// From information metadata at source: (Piet) Mondrian compositions computed using shape grammar:
// - 'A' adds vertical lines,
// - 'B' adds horizontal lines
// - 'C' adds a vertical line between horizontal lines (segmented or within a rectangle), and
// - 'D' adds a horizontal line between vertical lines (segmented or within another rectangle).
// The text field controls the
// number of patches that are coloured. For more information see DEPENDENCIES and USAGE below. For information on features
// added after the initial port, see ADDITIONAL FEATURES, below.
//
// DEPENDENCIES
// - Processing (possibly only v4 or higher)
// - controlP5 LIBRARY. From the Processing IDE: Tools menu > Manage Tools.. > Libraries tab > type controlp5 in the
//   search field > click the library in the search result > click install, wait for download and install to complete.
//
// LICENSE
// Creative Commons Share-Alike Attribution, by Richard Alexander Hall, May 2026, ported from code by another developer,
// as noted under DESCRIPTION.
//
// USAGE
// - double click to open the sketch in the Processing IDE, or open it in any IDE etc. that can run Processing
// - run the sketch
// - click on the GRAMMAR STRING text box to edit line construction grammar (any combination of the letters
//   A, B, C, and D, repetition allowed). OR click the SHUFFLE GRAMMER button to get a new random grammar
// - edit other parameters in text areas to your wishes also, and toy with the various buttons
// - press ENTER in any field where you have edited the values to generate a new or tweaked composition based on that setting
// - use the RAPID LINES, RAPID PATCH, etc. buttons to control which elements change per generation
// - press S to save PNG and/or SVG (see booleans at top). Click PNG/SVG buttons to export (buttons override booleans)
// - click "RAPID GEN" to enter generation mode. The text "RAPID GEN" on the button will change to "STOP." Press "STOP" to exit
// RAPID GEN mode. In RAPID GEN mode, the sketch generates and saves endless variations with the current grammar etc. settings.
// RAPID API mode toggled on with a press of that button retrieves a new palette from an API and uses it with new variants.
//
// NOTES
// There are global variables that can alter properties and behavior not modifiable via the UI (buttons etc). They include the
// artwork dimensions, behavior modes, and the base palette. (That may be all of them.) Look for them early in the functional
// code below, and alter them and re-run the sketch to see the changes they put in effect.
//
// ADDITIONAL FEATURES
// Features have been added since the base port:
// - update to dynamic grid system that keeps grid division (resultant cells) roughly (or exactly) square for any canvas aspect ratio
// - implement color palette retrieval, via button press, from a palette collection API
//   - with a text field for how many colors from the palette so use (subset, 0 = all colors, a number higher than available will
//     auto-clamp to the total available)
//   - with min and max color count fields that control the API query parameters (min= and max=), min 0 = no minimum, max 0 = no maximum
// - PNG and SVG export with full embedded (SVG) or txt sidecar (PNG) metadata of all creation paramaters (grammar, palette name etc.)
// - line collision avoidance to prevent overlapping lines (lines may still cluster closely)
// - redesign parameter UI with better contrast and for new features
// - custom Mondrian palette with colors I reckon he used in his neoplastic paintings
// - dynamic line weight scaling based on canvas width (proportional to a reference canvas size)
// - random line weight per sketch run between scaled minimum and maximum
// - option to randomize line construction grammar
// - ability to toggle grid lines off or on, showing perfect tile border alignment with lines off
// - RAPID GEN mode: infinite, rapid generation of variants (frame-based state machine, no background threading)
//   - auto-save of variants to PNG and / or SVG controlle by global booleans that can be hacked (exportPNG, exportSVG)
// - RAPID GEN sub-modes: control random lines, patches, colours, API retrieval from a collection, and grid grammar per variant
//   - with hard-coded delay between palette retrievals to allow render and / or export of many variants per palette
//
//
// CODE
String scriptVersion = "2.36.2";
String scriptName = "Mondrian_Processing";
String paletteSource = "custom_mondrian";
String lastAPIPaletteName = "";
String lastAPIPaletteURL = "";
String paletteString = "";
int errorLabelHideTime = 0;

import processing.svg.*;
import java.util.Collections;
import java.util.Calendar;

// Export settings
boolean exportPNG = true;
boolean exportSVG = true;

// IF adaptElementsToCanvasScale is true, any painting of any size is effectively a blown up or
// miniaturized painting with Mondrian real-world typical element scales adjusted up or down. No
// matter what size you make the canvas, the Mondrian-esque lines and area fills will scale
// up or down so that the proportions or weight of lines typical of his paintings are scaled. In short
// think of it as taking a Mondrian painting and rezising it with all proportions intact.
// IF adaptElementsToCanvasScale is set to false, you can think of it as "real life scale art elements
// in cut or extend canvas mode." It is like taking the real-world scale of any Mondrian neoplastic
// painting and cutting and pasting portions of it to fit into smaller scale OR fitting the same
// real-life scale OR extending the painting with more real-life scale elements. Lines and fills will
// remain at "life size" no matter how large or small the canvas. For example with a much larger canvas,
// it the elements will be similar to real-life scale Mondrian used, but the elements will be extended
// over the larger canvas to add more elements overall across the surface, if the lines grammar allows.
// Whereas a smaller canvas will maintain "real world" scale lines but overall possibly less detail
// (again, the cut and paste real world scale metaphor).
// Hard-coded default: true:
boolean adaptElementsToCanvasScale = true;
// furtherScaleFactor is an additional percent calculation after the hard-coded scale calculation
// to make the line weight heaver or lighter after that. To make lines heavier, set furtherScaleFactor
// higher than 1, e.g. 1.2 will makes lines 120% of default scale; it is a percent as decimal
// multiplier. Or set it to a decimal lower than 1 to make a lighter than default line weight.
// NOTE: in either and all cases, an absolute minimum line weight is enforced that overrides anything
// deemed too light; see the ABSOLUTE_MIN_WEIGHT variable declaration.
// The canonical hard-coded default for furtherScaleFactor is 1:
float furtherScaleFactor = 1;

// Layout settings
// An assumed real life "average" art width and height from surveying many Mondrian works of an assumed
// similar era style (few colors, mostly squarish paintings of not so many lines) i0:
// 67.19cm x 62.92cm; or 15.43in x	14.45in, which @ 72dpi is 1112px x 1040px;
// aspect w/h = 1.069 -- pretty much, he liked very nearly square canvases, a smidge tall, but
// there was variation.
// Note that a historical prior average exists; it was found that of collected examples some were
// not measured in the average. The new average is smaller and much nearer square.
// Since the new average fits comfortably on virtually all modern monitors, let's use that:
// Hard-coded "average" Mondrian painting size:
// 1112 x 1040
int artWidth = 1112;
int artHeight = 1040;
int uiPanelHeight = 120;  // Height reserved for UI controls below artwork
int gridSizeReference = 32;  // Reference grid size for the shorter dimension; orig. 32 and hard-coded may differ

// - line weight notes:
//  - piet-mondriaan-1930-mondrian-composition-ii-in-red-blue-and-yellow.jpg resized to real life dimension (72dpi @ cm size match) ; ref width 2438; line match at weight 68
//  - Composition_A_by_Piet_Mondrian_Galleria_Nazionale_d'Arte_Moderna_e_Contemporanea.jpg resized to real life dimension (72dpi @ cm size match) ; ref width 2594; line match at weight 22
// FROM THAT ^ : Line weight configuration - PROPORTIONAL SCALING
// Reference dimensions: max canvas width = 2438px
// - At 2438px width:
//  - minimum line weight matching Mondrian neoplastic paintings real-world size is: 22px
//  - maximum line weight matching Mondrian neoplastic paintings real-world size is: 68px
final float REFERENCE_WIDTH = 2438;
final float REFERENCE_MIN_WEIGHT = 22;
final float REFERENCE_MAX_WEIGHT = 68;

float currentLineWeight;  // Will be set randomly on each run
float minLineDistance;    // Minimum distance between lines

// Calculated dimensions
int canvasWidth;
int canvasHeight;
int gridSizeX;           // Number of horizontal divisions
int gridSizeY;           // Number of vertical divisions


// Number of lines reference from the same assumed era-representative set:
// Minimum lines: 4
// Maximum lines: 14 plus some colored lines; 14.6?; 15?
// Average number of lines: 9.19? (9)
// From that; grammar:
// previous 99-character option and another previous option:
// String grammar = "ABBAABACDBDAABAADDACCDDDDCAABBAAACBDCCCBAADDCABDBDACAADDBCCCCCDADBBDBDBCDDABBABBAABCDABCABDBDADBABC";
// String grammar = "ABBAABACDBDAABAADDACCDDDDCAABBAAACBDCCCBAADDCABDBDACAA";
// A new randomly generated option for 9 lines; here are some options; one of these is picked:
// DBDDCACAB, BAADDBADC, CAABCBDDB, DDADBCBAB, CDACBCDBA, DBACBAACA, _> BABDDCCAD <_,
// DABDCBBAD, DBCABBDCB, DCDBABDBD, BCBADBBBD, BADCABDAD, DCDACDCBA
String grammar = "BABDDCCAD";
// The maximum possible total number of letters in a randomly generated grammar is
// established in GRAMMAR_LENGTH_HARD_LIMIT in the class in GrammarGenerator.pde.
// The grammar length is configurable at runtime through the GRAMMAR MAX UI field.
// At the moment for percent to patch, I'm teleporting a percent maybe nearer what
// was used in an era of still less lines but more colors in Mondrian's work. From
// the era I chose lines form the patch fill percent could easily be less than half
// or even a third of patches on average.
// Options for higher fill era could be 0.67; for lower fill era 0.33:
float percentToPatch = 0.33;

// RAPID GEN mode - frame-based state machine (no background thread)
boolean rapidGenMode = false;
boolean rapidGenGenerating = false;
int rapidGenExportDelay = 0;
boolean rapidGenExportQueued = false;

// RAPID GEN sub-modes
boolean rapidLines = true;    // Shuffle lines with every new variant (default ON)
boolean rapidPatch = true;    // Shuffle patches with every new variant (default ON)
boolean rapidColour = true;   // Shuffle colours with every new variant (default ON)
boolean rapidAPI = false;     // Fetch new palette for every variant (default OFF)
boolean rapidGrammar = false;  // Randomize grammar (types and combinations of lines) for every variant (default OFF)
boolean pendingAPICall = false;
int apiCallStartTime = 0;
int APImillisElapsed = 0;
boolean newPaletteReady = false;
final int API_TIMEOUT_MS = 9200;  // timout in milliseconds
boolean APIcallDelaySet = false;   // tells whether a delay has been set to call the color retreival API
final int API_DELAY_BETWEEN_CALLS = 9650;   // time in ms (1000ms = 1s) between new API calls

String pendingExportBaseName = null;  // for paired rapid gen PNG and SVG exports

String statusMessage = "";
int statusMessageTimer = 0;

int placedLinesCount = 0;

boolean renderLines = true;  // Set to false to hide lines. Can be toggled via UI button

// We can do this because of the tab or import of the code file GrammarGenerator.pde, in the same directory:
GrammarGenerator grammarGenerator;

// CUSTOM MONDRIAN PALETTE (inspired by color analysis of original works)
// NOTES:
// - #f6f6f6 (white) is EXCLUDED from this palette - it's reserved for canvas background only!
// - The full possible set is taken from careful hand-anlysis of an era of Mondrian's work where
//   he used more colors. For another era, use only red, yellow and blue.
color[] customMondrianPalette = {
	#f22a27,   // Mondrian Red v2
  // #bd002d,  // ALTERNATE Old Glory more vibrant red
	#f89027,   // Mondrian Orange v2
	#ffcf30,   // Mondrian Yellow
	#050506,   // Mondrian Black
  // #392928, ALTERNATE of black for dark lines that I picked which looks great with RYB, very dark russet seeming purplish
  // #27151e another alternate of black
	#0f0c9b,   // Mondrian Blue v2
  // #3125b4,  // ALTERNATE Old Glory more vibrant blue
	#5168a3,   // Mondrian Drab Blue
	#b1b1b1,   // Mondrian Gray
};

// Canvas white color (never used for patches)
final color CANVAS_WHITE = #f6f6f6;

// Line color (almost-black, warm)
final color LINE_COLOR = #050506;

// Color palette system
color[] fullPalette;
color[] activePalette;

// Base API URL (min / max etc. parameters will be appended dynamically)
String apiBaseURL = "https://earthbound.io/api/palettes/random";

// ArrayLists for dynamic arrays
ArrayList<Integer> A_gr;
ArrayList<Integer> B_gr;
ArrayList<Integer> A_add;
ArrayList<Integer> B_add;
ArrayList<Integer> C_add;
ArrayList<Integer> C_st;
ArrayList<Integer> C_ed;
ArrayList<Integer> D_add;
ArrayList<Integer> D_st;
ArrayList<Integer> D_ed;
ArrayList<Integer> x1;
ArrayList<Integer> y1;
ArrayList<Integer> x2;
ArrayList<Integer> y2;
ArrayList<Integer> xs1;
ArrayList<Integer> ys1;
ArrayList<Integer> xs2;
ArrayList<Integer> ys2;
ArrayList<Integer> rec_col;
ArrayList<Integer> num;


void settings() {
  pixelDensity(1);

  canvasWidth = artWidth;
  canvasHeight = artHeight + uiPanelHeight;

  size(canvasWidth, canvasHeight, P2D);

  // Disable global smoothing
  noSmooth();
}

void setup() {
  surface.setTitle(scriptName + " v" + scriptVersion);

  // Initialize a random grammar generator. It generates one grammar on demand.
  grammarGenerator = new GrammarGenerator(GrammarGenerator.GRAMMAR_LENGTH_HARD_LIMIT);
  println("Grammar generator ready: maximum total grammar length " +
          grammarGenerator.getMaxTotalLength() + ", possible grammars " +
          grammarGenerator.getTotalCount());

  // Randomize initial grammar
  // grammar = grammarGenerator.getRandomGrammar();
  // println("Initial random grammar: " + grammar);

  calculateLineWeight();

  background(CANVAS_WHITE);

  calculateGrid();
  minLineDistance = currentLineWeight * 2; // Minimum pixels between line centers

  // Initialize ControlP5 UI FIRST so text fields exist for palette functions
  setupUI();

  // Update grammar field to show the random grammar
  grammarField.setText(grammar);

  // Initialize with custom Mondrian palette (now safe - colorCountField exists)
  initCustomMondrianPalette();

  // Update the color count field with actual palette size
  colorCountField.setText(str(fullPalette.length));

  // Enable grammar rapid gen mode by default
  rapidGrammar = true;
  // Update the toggle UI to reflect the enabled state
  if (rapidGrammarToggle != null) {
    rapidGrammarToggle.setValue(1);
    rapidGrammarToggle.setColorCaptionLabel(color(64));
  }

  crv();
  patch();
  colour();

  // Force nearest-neighbor sampling, which disables anti-aliasing
  // for all geometry, which would cause inconsistent line (black box)
  // width appearance:
  ((PGraphicsOpenGL)g).textureSampling(2);

  println("Line weight: " + currentLineWeight + "px (scaled from " + artWidth + "px width)");
  println("Min line distance: " + minLineDistance + "px");
  println("Using custom Mondrian palette with " + fullPalette.length + " colors (white reserved for canvas)");
  int apiMin = parseInt(apiColorsMinField.getText());
  int apiMax = parseInt(apiColorsMaxField.getText());
  println("API min colors: " + apiMin + (apiMin == 0 ? " (no minimum)" : "") + ", max colors: " + (apiMax == 0 ? "unlimited" : str(apiMax)));
}

// The setupUI() function could be here but it is in UI_Controls.pde in the same folder, auto-imported by Processing.

void grammarField(String value) {
  // Filter to only A,B,C,D
  String cleaned = "";
  String invalidChars = "";
  for (int i = 0; i < value.length(); i++) {
    char c = Character.toUpperCase(value.charAt(i));
    if (c == 'A' || c == 'B' || c == 'C' || c == 'D') {
      cleaned += c;
    } else if (c != 'A' && c != 'B' && c != 'C' && c != 'D' && c != ' ') {
      // Track invalid characters (ignore spaces)
      if (invalidChars.indexOf(c) == -1) {
        invalidChars += c;
      }
    }
  }
  
  // Check if any invalid characters were removed
  if (cleaned.length() != value.length() && value.length() > 0) {
    String invalidMsg = "WARNING: Invalid characters removed: " + invalidChars + " (use only A,B,C,D)";
    println(invalidMsg);
    errorLabel.setText(invalidMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 4000;
  } else {
    // Clear error if no invalid chars
    errorLabel.setText("");
    errorLabel.setVisible(false);
    errorLabelHideTime = 0;
  }
  
  // Check if grammar is empty after cleaning
  if (cleaned.length() == 0) {
    String emptyMsg = "ERROR: Grammar cannot be empty! Keeping previous grammar: " + grammar;
    println(emptyMsg);
    errorLabel.setText(emptyMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 4000;
    // Restore the previous grammar to the text field
    grammarField.setText(grammar);
    return;  // Don't update grammar
  }
  
  if (cleaned.length() > 0) {
    grammar = cleaned;
    grammarField.setText(grammar);
    if (!rapidGenMode) {
      crv();
      patch();
      colour();
    }
  }
}

void grammarMaxField(String value) {
  String enteredValue = value.trim();
  int requestedMax;

  try {
    requestedMax = Integer.parseInt(enteredValue);
  } catch (NumberFormatException e) {
    String errMsg = "ERROR: GRAMMAR MAX must be an integer from 1 to " +
                    GrammarGenerator.GRAMMAR_LENGTH_HARD_LIMIT + ". Keeping " +
                    grammarGenerator.getMaxTotalLength() + ".";
    println(errMsg);
    errorLabel.setText(errMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 5000;
    grammarMaxField.setText(str(grammarGenerator.getMaxTotalLength()));
    return;
  }

  if (requestedMax < 1) {
    String errMsg = "ERROR: GRAMMAR MAX must be at least 1. Keeping " +
                    grammarGenerator.getMaxTotalLength() + ".";
    println(errMsg);
    errorLabel.setText(errMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 5000;
    grammarMaxField.setText(str(grammarGenerator.getMaxTotalLength()));
    return;
  }

  if (requestedMax > GrammarGenerator.GRAMMAR_LENGTH_HARD_LIMIT) {
    String errMsg = "WARNING: GRAMMAR MAX is limited to " +
                    GrammarGenerator.GRAMMAR_LENGTH_HARD_LIMIT + " to keep random selection precise and practical.";
    println(errMsg);
    errorLabel.setText(errMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 5000;
    requestedMax = GrammarGenerator.GRAMMAR_LENGTH_HARD_LIMIT;
  }

  grammarGenerator.setMaxTotalLength(requestedMax);
  grammarMaxField.setText(str(grammarGenerator.getMaxTotalLength()));

  println("GRAMMAR MAX updated to " + grammarGenerator.getMaxTotalLength() +
          " (possible grammars: " + grammarGenerator.getTotalCount() + ")");
  resetStatusMessage();

  // Apply the new constraint immediately: generate a fresh grammar within
  // the new max and regenerate lines that match it. This gives ENTER in
  // GRAMMAR MAX the same net effect as SHUFFLE GRAMMAR followed by
  // SHUFFLE LINES (crv+patch does both), while respecting rapid-gen mode.
  if (!rapidGenMode) {
    grammar = grammarGenerator.getRandomGrammar();
    grammarField.setText(grammar);
    println("GRAMMAR MAX applied; regenerating grammar and lines.");
    crv();
    patch();
    colour();
  }
}

void percentField(String value) {
  int percent = int(value);
  if (percent >= 0 && percent <= 100) {
    percentToPatch = percent / 100.0;
    if (!rapidGenMode) {
      patch();
    }
  }
}

void colorCountField(String value) {
  int limit = int(value);
  if (limit < 0) limit = 0;
  if (limit > fullPalette.length) limit = fullPalette.length;
  colorCountField.setText(str(limit));
  updateActivePalette();
  if (!rapidGenMode) {
    colour();
  }
}

void apiColorsMinField(String value) {
  int newMin = parseInt(value);

  if (Float.isNaN(parseFloat(value))) {
    return;
  }

  if (newMin < 0) {
    newMin = 0;
    println("API MIN: Negative value entered, setting to 0 (no minimum)");
  }

  int currentMax = parseInt(apiColorsMaxField.getText());

  if (currentMax > 0 && newMin > currentMax) {
    println("WARNING: API min (" + newMin + ") > max (" + currentMax + "). Setting max = min.");
    errorLabel.setText("WARNING: API min > max, setting max = min");
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 4000;
    apiColorsMaxField.setText(str(newMin));
  }

  apiColorsMinField.setText(str(newMin));
  println("API min colors set to: " + (newMin == 0 ? "no minimum" : str(newMin)));
}

void apiColorsMaxField(String value) {
  int newMax = parseInt(value);

  if (Float.isNaN(parseFloat(value))) {
    return;
  }

  if (newMax < 0) {
    newMax = 0;
    println("API MAX: Negative value entered, setting to 0 (no maximum)");
  }

  int currentMin = parseInt(apiColorsMinField.getText());

  if (newMax > 0 && newMax < currentMin) {
    println("WARNING: API max (" + newMax + ") < min (" + currentMin + "). Setting max = min.");
    errorLabel.setText("WARNING: API max < min, setting max = min");
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 4000;
    newMax = currentMin;
  }

  apiColorsMaxField.setText(str(newMax));

  if (newMax == 0) {
    println("API max colors set to: unlimited");
  } else {
    println("API max colors set to: " + newMax);
  }
}

// Reset status message
void resetStatusMessage() {
  statusMessage = "";
  statusMessageTimer = 0;
}

// Toggle event handlers with text color inversion
void rapidLinesToggle(boolean value) {
  resetStatusMessage();
  rapidLines = value;
  if (value) {
    rapidLinesToggle.setColorCaptionLabel(color(64));   // Dark text when ON (white button)
  } else {
    rapidLinesToggle.setColorCaptionLabel(color(255));  // White text when OFF (dark button)
  }
  println("Rapid Lines: " + (rapidLines ? "ON" : "OFF"));
}

void rapidPatchToggle(boolean value) {
  resetStatusMessage();
  rapidPatch = value;
  if (value) {
    rapidPatchToggle.setColorCaptionLabel(color(64));
  } else {
    rapidPatchToggle.setColorCaptionLabel(color(255));
  }
  println("Rapid Patch: " + (rapidPatch ? "ON" : "OFF"));
}

void rapidColourToggle(boolean value) {
  resetStatusMessage();
  rapidColour = value;
  if (value) {
    rapidColourToggle.setColorCaptionLabel(color(64));
  } else {
    rapidColourToggle.setColorCaptionLabel(color(255));
  }
  println("Rapid Colour: " + (rapidColour ? "ON" : "OFF"));
}

void resetAll() {
  resetStatusMessage();
  if (rapidGenMode) stopRapidGenMode();
  grammar = "AABBCCDDDDDD";
  grammarField.setText(grammar);
  grammarGenerator.setMaxTotalLength(11);
  grammarMaxField.setText(str(grammarGenerator.getMaxTotalLength()));
  println("GRAMMAR MAX reset to " + grammarGenerator.getMaxTotalLength());
  percentToPatch = 0.33;
  percentField.setText("33");

  // Reset API min/max fields to defaults (min=3, max=0)
  apiColorsMinField.setText("3");
  apiColorsMaxField.setText("0");
  println("API min/max reset to: min=3, max=0 (unlimited)");

  initCustomMondrianPalette();
  colorCountField.setText(str(fullPalette.length));
  crv();
  patch();
  colour();
}

void rapidAPIToggle(boolean value) {
  resetStatusMessage();
  rapidAPI = value;
  if (value) {
    rapidAPIToggle.setColorCaptionLabel(color(64));
  } else {
    rapidAPIToggle.setColorCaptionLabel(color(255));
  }
  println("Rapid API: " + (rapidAPI ? "ON" : "OFF"));
}

void rapidGrammarToggle(boolean value) {
  resetStatusMessage();
  rapidGrammar = value;
  if (value) {
    rapidGrammarToggle.setColorCaptionLabel(color(64));
  } else {
    rapidGrammarToggle.setColorCaptionLabel(color(255));
  }
  println("Rapid Grammar: " + (rapidGrammar ? "ON" : "OFF"));
}

// Button event handlers
void shuffleLines() {
  resetStatusMessage();
  if (!rapidGenMode) {
    crv();
    patch();
  } else {
    println("Can't shuffle while RAPID GEN active");
  }
}

void toggleLines() {
  resetStatusMessage();
  renderLines = !renderLines;
  println("Lines: " + (renderLines ? "ON" : "OFF"));
  cp5.get(Button.class, "toggleLines")
     .setLabel(renderLines ? "LINES: ON" : "LINES: OFF");
}

void shufflePatch() {
  resetStatusMessage();
  if (!rapidGenMode) {
    patch();
  } else {
    println("Can't shuffle while RAPID GEN active");
  }
}

void shuffleColour() {
  resetStatusMessage();
  if (!rapidGenMode) {
    colour();
  } else {
    println("Can't shuffle while RAPID GEN active");
  }
}

void shuffleGrammar() {
  resetStatusMessage();
  if (!rapidGenMode) {
    // Get a random grammar from the generator
    grammar = grammarGenerator.getRandomGrammar();
    println("SHUFFLE GRAMMAR: Applying: " + grammar);
    grammarField.setText(grammar);

    // snipped from here and the immediately above code adapted:
    // previously here a large language model assumed that if it randomly
    // generated the same grammar as before we should try again. But that's
    // not an edge case I care about; repeating the grammar is acceptable.
    // if we get the same grammar that's fine, so just above we immediately
    // use whatever.

    // regenerate everything dependent on the grammar after it changes:
    crv();
    patch();   // Update patches for the new line layout
    colour();  // Recolor with new patches

  } else {
    println("Can't shuffle grammar while RAPID GEN active");
    errorLabel.setText("ERROR: Stop RAPID GEN first");
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 6000;
  }
}

void rapidGenToggle() {
  resetStatusMessage();
  if (rapidGenMode) {
    stopRapidGenMode();
    cp5.get(Button.class, "rapidGenToggle").setLabel("RAPID GEN");
  } else {
    boolean started = startRapidGenMode();
    if (started) {
      cp5.get(Button.class, "rapidGenToggle").setLabel("STOP");
    }
    // If start failed, button label stays "RAPID GEN"
  }
}

void apiColors() {
  resetStatusMessage();
  
  // Validate min/max before API call
  int minVal = parseInt(apiColorsMinField.getText());
  int maxVal = parseInt(apiColorsMaxField.getText());
  
  // If min > max, set min = max and show warning
  if (minVal > 0 && maxVal > 0 && minVal > maxVal) {
    String errMsg = "WARNING: API min (" + minVal + ") > max (" + maxVal + "). Setting min = max (" + maxVal + ")";
    println(errMsg);
    errorLabel.setText(errMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 4000;
    
    // Set min equal to max
    apiColorsMinField.setText(str(maxVal));
    minVal = maxVal;
  }
  
  fetchColorsFromAPI();
}

void exportPNGButton() {
  resetStatusMessage();
  exportToPNG();
}

void exportSVGButton() {
  resetStatusMessage();
  exportToSVG();
}

String buildAPIURL() {
  // Read current values directly from the text fields
  int minVal = parseInt(apiColorsMinField.getText());
  int maxVal = parseInt(apiColorsMaxField.getText());

  String url = apiBaseURL + "?";

  // Handle exact match case (min == max && both > 0)
  if (minVal > 0 && maxVal > 0 && minVal == maxVal) {
    return url + "exact=" + minVal;
  }

  boolean hasParam = false;
  if (minVal > 0) {
    url += "min=" + minVal;
    hasParam = true;
  }

  if (maxVal > 0) {
    if (hasParam) url += "&";
    url += "max=" + maxVal;
    hasParam = true;
  }

  // If no parameters (both 0), return base URL without parameters
  return hasParam ? url : apiBaseURL;
}

float scaleFactor = 1;
void calculateLineWeight() {
  // Calculate proportional scaling additional factor; SEE COMMENTS AT adaptElementsToCanvasScale declaraction:
  if (adaptElementsToCanvasScale == true) {
    scaleFactor = artWidth / REFERENCE_WIDTH;
  }
  // A wasted calculation if further ScaleFactor = 1; but so would a conditional check sorta be:
  scaleFactor *= furtherScaleFactor;

  // Calculate min and max for this canvas size
  float scaledMin = REFERENCE_MIN_WEIGHT * scaleFactor;
  float scaledMax = REFERENCE_MAX_WEIGHT * scaleFactor;

  // Apply lower bound clamping to prevent lines from being too thin
  // Minimum practical line weight may be 3px
  final float ABSOLUTE_MIN_WEIGHT = 4;
  if (scaledMin < ABSOLUTE_MIN_WEIGHT) {
    scaledMin = ABSOLUTE_MIN_WEIGHT;
    // Adjust max proportionally if min was clamped
    if (scaledMax < scaledMin + 2) {
      scaledMax = scaledMin + 2;
    }
  }

  // Randomly select line weight between scaled min and max
  currentLineWeight = random(scaledMin, scaledMax);

  // Round to nearest integer
  currentLineWeight = round(currentLineWeight);

  if (currentLineWeight < 1) currentLineWeight = 1;
}

void calculateGrid() {
  if (artWidth <= artHeight) {
    // Width is the shorter or equal dimension
    float cellSize = (float)artWidth / (float)gridSizeReference;
    gridSizeX = gridSizeReference;
    gridSizeY = Math.round((float)artHeight / cellSize);
  } else {
    // Height is the shorter dimension
    float cellSize = (float)artHeight / (float)gridSizeReference;
    gridSizeY = gridSizeReference;
    gridSizeX = Math.round((float)artWidth / cellSize);
  }

  // Ensure we have at least 2 divisions so lines can be placed
  if (gridSizeX < 2) gridSizeX = 2;
  if (gridSizeY < 2) gridSizeY = 2;

  println("Canvas: " + artWidth + "x" + artHeight);
  println("Grid: " + gridSizeX + " x " + gridSizeY);
  println("Cell size: ~" + ((float)artWidth / gridSizeX) + "px x " + ((float)artHeight / gridSizeY) + "px");
}

float getX(int gridPos) {
  return (float)gridPos * (float)artWidth / (float)gridSizeX;
}

float getY(int gridPos) {
  return (float)gridPos * (float)artHeight / (float)gridSizeY;
}

int getPixelX(int gridPos) {
  return Math.round((float)gridPos * (float)artWidth / (float)gridSizeX);
}

int getPixelY(int gridPos) {
  return Math.round((float)gridPos * (float)artHeight / (float)gridSizeY);
}

// Check if a vertical line at gridX would be too close to existing vertical lines
boolean isVerticalLineTooClose(int gridX, ArrayList<Integer> existingLines) {
  float pixelX = getX(gridX);
  for (int existing : existingLines) {
    float existingPixelX = getX(existing);
    if (Math.abs(pixelX - existingPixelX) < minLineDistance) {
      return true;
    }
  }
  return false;
}

// Check if a horizontal line at gridY would be too close to existing horizontal lines
boolean isHorizontalLineTooClose(int gridY, ArrayList<Integer> existingLines) {
  float pixelY = getY(gridY);
  for (int existing : existingLines) {
    float existingPixelY = getY(existing);
    if (Math.abs(pixelY - existingPixelY) < minLineDistance) {
      return true;
    }
  }
  return false;
}

void initCustomMondrianPalette() {
  fullPalette = new color[customMondrianPalette.length];
  for (int i = 0; i < customMondrianPalette.length; i++) {
    fullPalette[i] = customMondrianPalette[i];
  }
  paletteSource = "custom_mondrian";
  lastAPIPaletteName = "";
  lastAPIPaletteURL = "";
  updateActivePalette();
  println("Using custom Mondrian palette with " + fullPalette.length + " colors");
}

void updateActivePalette() {
  // Get limit from the text field, not from activePalette (which may be null)
  int limit = int(colorCountField.getText());
  if (limit <= 0 || limit >= fullPalette.length) {
    activePalette = new color[fullPalette.length];
    for (int i = 0; i < fullPalette.length; i++) {
      activePalette[i] = fullPalette[i];
    }
    println("Using all " + fullPalette.length + " colors");
  } else {
    ArrayList<Integer> indices = new ArrayList<Integer>();
    for (int i = 0; i < fullPalette.length; i++) {
      indices.add(i);
    }
    Collections.shuffle(indices);

    activePalette = new color[limit];
    for (int i = 0; i < limit; i++) {
      activePalette[i] = fullPalette[indices.get(i)];
    }
    println("Using " + limit + " random colors from palette of " + fullPalette.length);
  }
}

void fetchColorsFromAPI() {
  // Build URL with current min/max values
  String apiURL = buildAPIURL();
  println("Fetching colors from API " + apiURL + " ...");

  Thread t = new Thread(new Runnable() {
    public void run() {
      try {
        JSONObject json = loadJSONObject(apiURL);
        JSONArray colorArray = json.getJSONArray("colors");

        // Extract metadata
        lastAPIPaletteName = json.getString("paletteName");
        lastAPIPaletteURL = json.getString("textSourceURL");

        color[] newPalette = new color[colorArray.size()];
        for (int i = 0; i < colorArray.size(); i++) {
          String hexColor = colorArray.getString(i);
          newPalette[i] = unhex("FF" + hexColor.substring(1));
        }

        fullPalette = new color[newPalette.length];
        for (int i = 0; i < newPalette.length; i++) {
          fullPalette[i] = newPalette[i];
        }
        paletteSource = "api";

        // Update the color count field to show the full palette size
        colorCountField.setText(str(fullPalette.length));
        // and use the palette (including that fields' potentially changed number from the palette color count)
        updateActivePalette();
        // Reassign colors to patches using the newly retrieved palette (only if rapidGenMode is not active,
        // as that mode does the same thing with ever generation)
        if (!rapidGenMode) {
          colour();
        }
        // Signal that new palette is ready
        newPaletteReady = true;

        // Update status label with new palette name
        String labelString = scriptName + " v" + scriptVersion + " | Line: " + nf(currentLineWeight, 0, 0) + "px" + (rapidGenMode ? " | RAPID GEN ACTIVE" : "") + " | Palette: " + lastAPIPaletteName;
        statusLabel.get().setText("");
        statusLabel.setText(labelString);
        statusLabel.get().show();

        println("Successfully loaded " + fullPalette.length + " colors from API");
        println("Palette name: " + lastAPIPaletteName);
        println("Palette URL: " + lastAPIPaletteURL);
        
        // Clear any previous error message on success
        errorLabel.setText("");
        errorLabel.setVisible(false);
        errorLabelHideTime = 0;
        
      } catch (Exception e) {
        println("API fetch failed: " + e.getMessage());
        String errorMsg = "ERROR: API fetch failed - " + e.getMessage();
        errorLabel.setText(errorMsg);
        errorLabel.setVisible(true);
        errorLabelHideTime = millis() + 6000;
        // On failure, signal that call is done but no new palette
        newPaletteReady = true;
        // Keep existing palette, don't modify fullPalette
      }
    }
  });
  t.start();
}

String randomString(int length) {
  String chars = "bcdkmnpqrstvwyzBCDKMNPQRSTVWYZ78";
  String result = "";
  for (int i = 0; i < length; i++) {
    int index = (int)random(chars.length());
    result += chars.charAt(index);
  }
  return result;
}

void crv() {
  // println("DEBUG: crv() called with grammar = " + grammar);

  // Re-randomize line weight for this new composition
  calculateLineWeight();
  if (paletteSource.equals("api") && lastAPIPaletteName.length() > 0) {
    paletteString = " | Palette: " + lastAPIPaletteName;
  } else if (paletteSource.equals("api") && pendingAPICall) {
    paletteString = " | Fetching palette...";
  } else {
    paletteString = " | Palette: Built-in Mondrian";
  }
  // Proper ControlP5 label clear
  String labelString = scriptName + " v" + scriptVersion + " | Line: " + nf(currentLineWeight, 0, 0) + "px" + (rapidGenMode ? " | RAPID GEN ACTIVE" : "") + paletteString;
  statusLabel.get().setText("");  // Clear the internal label
  statusLabel.setText(labelString);
  statusLabel.get().show();  // Force redraw
  minLineDistance = currentLineWeight * 2;

  A_gr = new ArrayList<Integer>();
  B_gr = new ArrayList<Integer>();
  A_add = new ArrayList<Integer>();
  B_add = new ArrayList<Integer>();
  C_add = new ArrayList<Integer>();
  C_st = new ArrayList<Integer>();
  C_ed = new ArrayList<Integer>();
  D_add = new ArrayList<Integer>();
  D_st = new ArrayList<Integer>();
  D_ed = new ArrayList<Integer>();
  x1 = new ArrayList<Integer>();
  y1 = new ArrayList<Integer>();
  x2 = new ArrayList<Integer>();
  y2 = new ArrayList<Integer>();

  // First rectangle as canvas (0,0) to (gridSizeX, gridSizeY)
  x1.add(0);
  y1.add(0);
  x2.add(gridSizeX);
  y2.add(gridSizeY);

  // Fill A_gr with values 1..gridSizeX-1 (possible vertical split positions)
  // Fill B_gr with values 1..gridSizeY-1 (possible horizontal split positions)
  for (int i = 1; i < gridSizeX; i++) {
    A_gr.add(i);
  }
  for (int i = 1; i < gridSizeY; i++) {
    B_gr.add(i);
  }

  for (int charIdx = 0; charIdx < grammar.length(); charIdx++) {
    for (int f = 0; f < x1.size(); f++) {
      if (x1.get(f) > x2.get(f)) {
        int dum = x2.get(f);
        x2.set(f, x1.get(f));
        x1.set(f, dum);
      }
      if (y1.get(f) > y2.get(f)) {
        int dum = y2.get(f);
        y2.set(f, y1.get(f));
        y1.set(f, dum);
      }
    }

    char c = grammar.charAt(charIdx);
    if (c == 'A') {
      // Add a vertical line with collision avoidance
      if (A_gr.size() == 0) continue;

      // Find valid positions not too close to existing lines
      ArrayList<Integer> validPositions = new ArrayList<Integer>();
      for (int pos : A_gr) {
        if (!isVerticalLineTooClose(pos, A_add)) {
          validPositions.add(pos);
        }
      }

      // If no valid positions, fall back to any position
      ArrayList<Integer> sourceList = validPositions.size() > 0 ? validPositions : A_gr;
      int r_a = (int)random(sourceList.size());
      int val = sourceList.get(r_a);
      A_add.add(val);

      int rectCount = x1.size();
      for (int j = 0; j < rectCount; j++) {
        if (x1.get(j) < val && x2.get(j) > val) {
          x1.add(val);
          y1.add(y1.get(j));
          x2.add(x2.get(j));
          y2.add(y2.get(j));
          x2.set(j, val);
        }
      }
      A_gr.remove(Integer.valueOf(val));

    } else if (c == 'B') {
      // Add a horizontal line with collision avoidance
      if (B_gr.size() == 0) continue;

      // Find valid positions not too close to existing lines
      ArrayList<Integer> validPositions = new ArrayList<Integer>();
      for (int pos : B_gr) {
        if (!isHorizontalLineTooClose(pos, B_add)) {
          validPositions.add(pos);
        }
      }

      // If no valid positions, fall back to any position
      ArrayList<Integer> sourceList = validPositions.size() > 0 ? validPositions : B_gr;
      int r_b = (int)random(sourceList.size());
      int val = sourceList.get(r_b);
      B_add.add(val);

      int rectCount = y1.size();
      for (int w = 0; w < rectCount; w++) {
        if (y1.get(w) < val && y2.get(w) > val) {
          x1.add(x1.get(w));
          y1.add(val);
          x2.add(x2.get(w));
          y2.add(y2.get(w));
          y2.set(w, val);
        }
      }
      B_gr.remove(Integer.valueOf(val));

    } else if (c == 'C') {
      // Add a split vertical line
      if (A_gr.size() == 0) continue;

      int r_c = (int)random(A_gr.size());
      int val = A_gr.get(r_c);

      if (B_add.size() + D_add.size() == 0) {
        A_add.add(val);
        int rectCount = x1.size();
        for (int j = 0; j < rectCount; j++) {
          if (x1.get(j) < val && x2.get(j) > val) {
            x1.add(val);
            y1.add(y1.get(j));
            x2.add(x2.get(j));
            y2.add(y2.get(j));
            x2.set(j, val);
          }
        }
        A_gr.remove(r_c);
      } else {
        C_add.add(val);
        ArrayList<Integer> C_cont = new ArrayList<Integer>();
        C_cont.add(0);
        for (int q = 0; q < B_add.size(); q++) C_cont.add(B_add.get(q));
        if (D_add.size() > 0) {
          for (int kk = 0; kk < D_add.size(); kk++) {
            if (D_st.get(kk) < val && D_ed.get(kk) > val) {
              C_cont.add(D_add.get(kk));
            }
          }
        }
        C_cont.add(gridSizeY);
        Collections.sort(C_cont);
        int C_pick = 1 + (int)random(C_cont.size() - 1);
        C_st.add(C_cont.get(C_pick - 1));
        C_ed.add(C_cont.get(C_pick));

        int rectCount = x1.size();
        for (int j = 0; j < rectCount; j++) {
          if (x1.get(j) <= val && x2.get(j) >= val &&
              y1.get(j) >= C_cont.get(C_pick - 1) && y2.get(j) <= C_cont.get(C_pick)) {
            x1.add(val);
            y1.add(y1.get(j));
            x2.add(x2.get(j));
            y2.add(y2.get(j));
            x2.set(j, val);
          }
        }
        A_gr.remove(r_c);
      }

    } else if (c == 'D') {
      // Add a split horizontal line
      if (B_gr.size() == 0) continue;

      int r_d = (int)random(B_gr.size());
      int val = B_gr.get(r_d);

      if (A_add.size() + C_add.size() == 0) {
        B_add.add(val);
        int rectCount = y1.size();
        for (int w = 0; w < rectCount; w++) {
          if (y1.get(w) < val && y2.get(w) > val) {
            x1.add(x1.get(w));
            y1.add(val);
            x2.add(x2.get(w));
            y2.add(y2.get(w));
            y2.set(w, val);
          }
        }
        B_gr.remove(r_d);
      } else {
        D_add.add(val);
        ArrayList<Integer> D_cont = new ArrayList<Integer>();
        D_cont.add(0);
        for (int p = 0; p < A_add.size(); p++) D_cont.add(A_add.get(p));
        if (C_add.size() > 0) {
          for (int kk = 0; kk < C_add.size(); kk++) {
            if (C_st.get(kk) < val && C_ed.get(kk) > val) {
              D_cont.add(C_add.get(kk));
            }
          }
        }
        D_cont.add(gridSizeX);
        Collections.sort(D_cont);
        // NOTE! A previous cast rounding error made this always pick the 1st quadrant in
        // a case of an AB cross! Fixed now; it will pick from any quadrant. Similar fixed issue
        // with ABC:
        int D_pick = 1 + (int)random(D_cont.size() - 1);

        D_st.add(D_cont.get(D_pick - 1));
        D_ed.add(D_cont.get(D_pick));

        int rectCount = y1.size();
        for (int w = 0; w < rectCount; w++) {
          if (y1.get(w) <= val && y2.get(w) >= val &&
              x1.get(w) >= D_cont.get(D_pick - 1) && x2.get(w) <= D_cont.get(D_pick)) {
            x1.add(x1.get(w));
            y1.add(val);
            x2.add(x2.get(w));
            y2.add(y2.get(w));
            y2.set(w, val);
          }
        }
        B_gr.remove(r_d);
      }
    }
  }
  // count total placed lines
  placedLinesCount = A_add.size() + B_add.size() + C_add.size() + D_add.size();
  println("Placed lines: " + placedLinesCount + " (A:" + A_add.size() + 
          " B:" + B_add.size() + " C:" + C_add.size() + " D:" + D_add.size() + ")");
}

void patch() {
  num = new ArrayList<Integer>();
  for (int i = 0; i < x1.size(); i++) num.add(i);
  Collections.shuffle(num);

  int q = (int)(x1.size() * percentToPatch);
  xs1 = new ArrayList<Integer>();
  ys1 = new ArrayList<Integer>();
  xs2 = new ArrayList<Integer>();
  ys2 = new ArrayList<Integer>();

  for (int i = 0; i < q; i++) {
    int idx = num.get(i);
    xs1.add(x1.get(idx));
    xs2.add(x2.get(idx));
    ys1.add(y1.get(idx));
    ys2.add(y2.get(idx));
  }
}

void colour() {
  rec_col = new ArrayList<Integer>();
  if (fullPalette == null || fullPalette.length == 0) {
    initCustomMondrianPalette();
  }
  
  // Refresh the active palette every time to get a fresh random subset
  updateActivePalette();
  
  for (int i = 0; i < x1.size(); i++) {
    rec_col.add((int)random(activePalette.length));
  }
}

// Draw a rectangle representing a line segment
void drawLineBox(float x1, float y1, float x2, float y2, float thickness) {
  float halfThick = thickness / 2.0f;

  rectMode(CORNERS);
  noStroke();
  fill(LINE_COLOR);

  if (abs(x1 - x2) < 0.1) {
    // Vertical box - force integer coordinates using floor/ceil to prevent gaps
    float centerX = x1;
    float top = y1;
    float bottom = y2;
    int left = (int)Math.floor(centerX - halfThick);
    int right = (int)Math.floor(centerX + halfThick) + 1;
    int topInt = (int)Math.floor(top);
    int bottomInt = (int)Math.floor(bottom) + 1;
    rect(left, topInt, right, bottomInt);
  } else if (abs(y1 - y2) < 0.1) {
    // Horizontal box - force integer coordinates using floor/ceil to prevent gaps
    float centerY = y1;
    float left = x1;
    float right = x2;
    int top = (int)Math.floor(centerY - halfThick);
    int bottom = (int)Math.floor(centerY + halfThick) + 1;
    int leftInt = (int)Math.floor(left);
    int rightInt = (int)Math.floor(right) + 1;
    rect(leftInt, top, rightInt, bottom);
  }
}

void drawArtwork() {
  // Draw colored patches using active palette (white NEVER appears here)
  // Use shared, integer-aligned grid boundaries. Every shared boundary is
  // calculated once by grid position.
  for (int h = 0; h < xs1.size(); h++) {
    rectMode(CORNERS);
    noStroke();
    int paletteIndex = rec_col.get(h);
    if (activePalette.length > 0) {
      fill(activePalette[paletteIndex % activePalette.length]);
    } else {
      fill(200);  // Fallback gray (should never happen)
    }

    int left = getPixelX(xs1.get(h));
    int top = getPixelY(ys1.get(h));
    int right = getPixelX(xs2.get(h));
    int bottom = getPixelY(ys2.get(h));

    rect(left, top, right, bottom);
  }

  // Draw grid lines as boxes
  if (renderLines) {
    fill(LINE_COLOR);
    noStroke();
    float halfThick = currentLineWeight / 2.0f;

    // A lines - vertical full lines
    for (int kk = 0; kk < A_add.size(); kk++) {
      float x = getX(A_add.get(kk));
      int left = (int)Math.floor(x - halfThick);
      int right = (int)Math.floor(x + halfThick) + 1;
      rect(left, 0, right, artHeight);
    }

    // B lines - horizontal full lines
    for (int kk = 0; kk < B_add.size(); kk++) {
      float y = getY(B_add.get(kk));
      int top = (int)Math.floor(y - halfThick);
      int bottom = (int)Math.floor(y + halfThick) + 1;
      rect(0, top, artWidth, bottom);
    }

    // C lines - segmented vertical
    for (int kk = 0; kk < C_add.size(); kk++) {
      float x = getX(C_add.get(kk));
      float y1 = getY(C_st.get(kk));
      float y2 = getY(C_ed.get(kk));

      int left = (int)Math.floor(x - halfThick);
      int right = (int)Math.floor(x + halfThick) + 1;
      int top = (int)Math.floor(y1);
      int bottom = (int)Math.floor(y2) + 1;
      rect(left, top, right, bottom);
    }

    // D lines - segmented horizontal
    for (int kk = 0; kk < D_add.size(); kk++) {
      float x1 = getX(D_st.get(kk));
      float x2 = getX(D_ed.get(kk));
      float y = getY(D_add.get(kk));

      int left = (int)Math.floor(x1);
      int right = (int)Math.floor(x2) + 1;
      int top = (int)Math.floor(y - halfThick);
      int bottom = (int)Math.floor(y + halfThick) + 1;
      rect(left, top, right, bottom);
    }
  }
}

boolean startRapidGenMode() {
  if (rapidGenMode) return false;

  // Check if at least one sub-mode is active
  if (!rapidLines && !rapidPatch && !rapidColour && !rapidAPI && !rapidGrammar) {
    println("ERROR: Cannot start RAPID GEN mode - no sub-modes are active!");
    println("  Enable at least one of: Rapid Lines, Rapid Patch, Rapid Colour, Rapid API, or Rapid Grammar");
    
    String errorMsg = "ERROR: Enable at least one RAPID mode (Lines, Patch, Colour, API, Grammar)";
    statusMessage = errorMsg;
    errorLabel.setText(errorMsg);
    errorLabel.setVisible(true);
    errorLabelHideTime = millis() + 6000;
    return false;
  }

  rapidGenMode = true;
  rapidGenGenerating = false;
  rapidGenExportDelay = 0;
  rapidGenExportQueued = false;
  println("RAPID GEN mode started - generating and saving variations");
  println("  Rapid Lines: " + (rapidLines ? "ON" : "OFF"));
  println("  Rapid Patch: " + (rapidPatch ? "ON" : "OFF"));
  println("  Rapid Colour: " + (rapidColour ? "ON" : "OFF"));
  println("  Rapid API: " + (rapidAPI ? "ON" : "OFF"));
  println("  Rapid Grammar: " + (rapidGrammar ? "ON" : "OFF"));
  
  // Clear error on successful start
  errorLabel.setText("");
  errorLabel.setVisible(false);
  errorLabelHideTime = 0;
  
  return true;
}

void stopRapidGenMode() {
  rapidGenMode = false;
  rapidGenGenerating = false;
  rapidGenExportQueued = false;
  // Clear any pending API calls
  pendingAPICall = false;
  newPaletteReady = false;
  println("RAPID GEN mode stopped.");
}

void generateRapidVariant() {
  boolean linesChanged = false;

  // Randomize grammar if rapidGrammar is on
  if (rapidGrammar) {
    String newGrammar = grammarGenerator.getRandomGrammar();
    println("RAPID GRAMMAR: Generated: " + newGrammar);  // Print to stdout

    if (!newGrammar.equals(grammar)) {
      grammar = newGrammar;
      println("RAPID GRAMMAR: Applying: " + grammar);  // Print to stdout

      // Update the text field display
      grammarField.setText(grammar);
      // Force the text field to redraw
      grammarField.setColorBackground(color(64));

      linesChanged = true;
    }
  }

  if (rapidLines || linesChanged) {
    crv();  // Generates new line configuration and random line weight
    linesChanged = true;
  }

  // If lines changed, we MUST also run patch() to update patch geometry,
  // regardless of rapidPatch setting. Otherwise patches from old grid
  // will be drawn on new grid lines.
  if (rapidPatch || linesChanged) {
    patch();  // Shuffle which patches are colored
  }

  if (rapidColour) {
    colour();  // Shuffle colors assignment
  }

  // API handling is separate and happens in draw()
}

int crashCount = 0;
void draw() {
  // Draw background for the UI panel area (below the artwork)
  fill(color(uiBackgroundColor));
  noStroke();
  rect(0, artHeight, width, uiPanelHeight);

  // Now draw the white artwork background
  fill(CANVAS_WHITE);
  rect(0, 0, artWidth, artHeight);

  // RAPID GEN state machine
  if (rapidGenMode) {
    // Check for pending API response if rapidAPI is on
    if (rapidAPI && pendingAPICall) {
      // Check for timeout
      if (millis() - apiCallStartTime > API_TIMEOUT_MS) {
        println("RAPID API: Timeout after 12 seconds - continuing with existing palette");
        pendingAPICall = false;
        newPaletteReady = false;
      } else if (newPaletteReady) {
        // API call completed successfully (or failed but newPaletteReady flagged)
        if (fullPalette.length > 0) {
          updateActivePalette();
          colour();  // Recolor with new palette
          println("RAPID API: New palette applied (" + fullPalette.length + " colors)");
        }
        pendingAPICall = false;
        newPaletteReady = false;
      } else {
        // Still waiting for API - pause generation cycle
        // Don't proceed with generation until API responds
        // We'll just redraw current artwork
        drawArtwork();
        // Don't return - let exports still happen
      }
    }

    if (rapidGenExportDelay > 0) {
      rapidGenExportDelay--;
    } else if (rapidGenExportQueued) {
      // Generate base name now for paired export
      pendingExportBaseName = getExportFileBaseName();
      rapidGenExportQueued = false;
      rapidGenExportDelay = 2;  // Brief pause between cycles
      println("--- RAPID GEN: Cycle complete ---");
    } else if (!rapidGenGenerating) {
      // Start new generation
      rapidGenGenerating = true;
      println("--- RAPID GEN: Generating variant ---");

      try {
        generateRapidVariant();
      } catch (IndexOutOfBoundsException e) {
        crashCount++;
        println("!!! CRASH #" + crashCount + " !!!");
        println("  Failed grammar: " + grammar);
        println("  Grammar length: " + grammar.length());
        println("  Exception: " + e.getMessage());
        rapidGenGenerating = false;
        rapidGenExportQueued = false;
        rapidGenExportDelay = 0;
        return;
      }

      if (rapidAPI && !pendingAPICall) {
        if (!APIcallDelaySet) {
          APIcallDelaySet = true;
          // set start time for API all delay
          APImillisElapsed = millis();
          println("APIcallDelaySet: have set APImillisElapsed " + APImillisElapsed + " to wait for call");
        } else {
          // if the intended delay between API calls has elapsed, try an API call
          if (millis() - APImillisElapsed > API_DELAY_BETWEEN_CALLS)
          {
            APIcallDelaySet = false;
            pendingAPICall = true;
            newPaletteReady = false;
            apiCallStartTime = millis();
            fetchColorsFromAPI();
            println("Color retrieval API: Fetching new palette...");
            // Note: We already generated the variant, now wait for API to update colors for NEXT cycle
          }
        }
      }

      rapidGenGenerating = false;
      rapidGenExportQueued = true;
      rapidGenExportDelay = 3;  // Wait 3 frames for rendering to stabilize
      println("--- RAPID GEN: Exports queued (will export in " + rapidGenExportDelay + " frames) ---");
    }
  }

  drawArtwork();

  // Process pending rapid gen export with paired naming
  if (pendingExportBaseName != null) {
    if (exportPNG) exportToPNG(pendingExportBaseName);
    if (exportSVG) exportToSVG(pendingExportBaseName);
    pendingExportBaseName = null;
  }

  if (errorLabelHideTime > 0 && millis() > errorLabelHideTime) {
    String clearString = String.format("%-80s", "");
    errorLabel.setText(clearString);
    errorLabelHideTime = 0;
  }
}

String getExportFileBaseName() {
  Calendar cal = Calendar.getInstance();
  String rnd_chars_for_timestamp_end = randomString(6);
  return String.format("%04d_%02d_%02d_%02d_%02d_%02d__%04d_%s",
    cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH),
    cal.get(Calendar.HOUR_OF_DAY), cal.get(Calendar.MINUTE), cal.get(Calendar.SECOND),
    cal.get(Calendar.MILLISECOND), rnd_chars_for_timestamp_end
  );
}

// PNG export function that handles basename creation
// itself by creating the basename and passing it to the main function
void exportToPNG() {
  exportToPNG(getExportFileBaseName());
}

// main PNG export function
void exportToPNG(String baseName) {
  String filename = baseName + ".png";

  // Force rendering to complete before capture
  loadPixels();

  // Capture just the artwork area
  PImage artwork = get(0, 0, artWidth, artHeight);
  artwork.save(filename);

  // Save metadata as .txt with same base name
  String metadataFile = baseName + ".txt";
  PrintWriter output = createWriter(metadataFile);
  output.println("Created with " + scriptName + ".pde v" + scriptVersion);
  output.println("Dimensions: " + artWidth + "x" + artHeight);
  output.println("Grid: " + gridSizeX + "x" + gridSizeY);
  output.println("Grammar: " + grammar);
  output.println("Fill percentage: " + int(percentToPatch * 100) + "%");
  output.println("Line weight: " + currentLineWeight + "px (proportional to " + artWidth + "px width)");
  output.println("Line color: #" + hex(LINE_COLOR, 6));
  output.println("Canvas white: #" + hex(CANVAS_WHITE, 6));
  if (paletteSource.equals("api") && lastAPIPaletteURL.length() > 0) {
    output.println("Color palette source URL: " + lastAPIPaletteURL);
    if (lastAPIPaletteName.length() > 0) {
      output.println("Palette name: " + lastAPIPaletteName);
    }
  } else {
    output.println("Color palette source: " + paletteSource);
  }
  int minVal = parseInt(apiColorsMinField.getText());
  int maxVal = parseInt(apiColorsMaxField.getText());
  output.println("API query parameters - min: " + minVal + (minVal == 0 ? " (no minimum)" : "") + ", max: " + (maxVal == 0 ? "unlimited" : str(maxVal)));
  if (fullPalette != null) {
    output.println("Full palette size: " + fullPalette.length);
    output.println("Colors in full palette (excluding white):");
    for (int i = 0; i < fullPalette.length; i++) {
      output.println("#" + hex(fullPalette[i], 6));
    }
  }
  output.println("Active colors: " + activePalette.length);
  output.println("Placed lines: " + placedLinesCount);
  output.println("Line breakdown - A:" + A_add.size() + " B:" + B_add.size() + 
               " C:" + C_add.size() + " D:" + D_add.size());
  output.flush();
  output.close();
  println("Saved PNG: " + filename);
}

// SVG export function that handles basename creation
// itself by creating the basename and passing it to the main function
void exportToSVG() {
  exportToSVG(getExportFileBaseName());
}

// Main SVG export function
void exportToSVG(String baseName) {
  String filename = baseName + ".svg";

  PrintWriter output = createWriter(filename);

  // Write SVG header - NO SCALING
  output.println("<?xml version=\"1.0\" encoding=\"UTF-8\"?>");
  output.println("<svg xmlns=\"http://www.w3.org/2000/svg\"");
  output.println("     xmlns:xlink=\"http://www.w3.org/1999/xlink\"");
  output.println("     xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\"");
  output.println("     xmlns:cc=\"http://creativecommons.org/ns#\"");
  output.println("     xmlns:dc=\"http://purl.org/dc/elements/1.1/\"");
  output.println("     width=\"" + artWidth + "\"");
  output.println("     height=\"" + artHeight + "\"");
  output.println("     viewBox=\"0 0 " + artWidth + " " + artHeight + "\">");

  // Add metadata using variables
  output.println("  <metadata>");
  output.println("    <rdf:RDF>");
  output.println("      <cc:Work rdf:about=\"\">");
  output.println("        <dc:description>");
  output.println("          Created with " + scriptName + ".pde v" + scriptVersion);
  output.println("          Dimensions: " + artWidth + "x" + artHeight);
  output.println("          Grid: " + gridSizeX + "x" + gridSizeY);
  output.println("          Grammar: " + grammar);
  output.println("          Fill percentage: " + int(percentToPatch * 100) + "%");
  output.println("          Line weight: " + currentLineWeight + "px");
  output.println("          Placed lines: " + placedLinesCount);
  output.println("          Line breakdown - A:" + A_add.size() + " B:" + B_add.size() + 
                " C:" + C_add.size() + " D:" + D_add.size());
  output.println("          Line color: #" + hex(LINE_COLOR, 6));
  output.println("          Canvas white: #" + hex(CANVAS_WHITE, 6));
  if (lastAPIPaletteURL.length() > 0) {
    output.println("          Color palette source URL: " + lastAPIPaletteURL);
    output.println("          Palette name: " + lastAPIPaletteName);
  } else {
    output.println("          Color palette source: " + paletteSource);
  }
  int minVal = parseInt(apiColorsMinField.getText());
  int maxVal = parseInt(apiColorsMaxField.getText());
  output.println("          API query parameters - min: " + minVal + (minVal == 0 ? " (no minimum)" : "") + ", max: " + (maxVal == 0 ? "unlimited" : str(maxVal)));
  if (fullPalette != null) {
    output.println("          Full palette size: " + fullPalette.length);
    output.println("          Colors in full palette (excluding white):");
    for (int i = 0; i < fullPalette.length; i++) {
      output.println("          #" + hex(fullPalette[i], 6));
    }
  }
  if (activePalette != null) {
    output.println("          Active colors: " + activePalette.length);
  }
  output.println("        </dc:description>");
  output.println("      </cc:Work>");
  output.println("    </rdf:RDF>");
  output.println("  </metadata>");

  // Draw canvas background using variable
  output.println("  <rect x=\"0\" y=\"0\" width=\"" + artWidth + "\" height=\"" + artHeight + "\" fill=\"#" + hex(CANVAS_WHITE, 6) + "\"/>");

  for (int h = 0; h < xs1.size(); h++) {
    // FAILED OPTION: draw all colored rectangles using the same shared pixel boundaries
    // as the raster renderer. Adjacent patches share edges exactly.
    // int left = getPixelX(xs1.get(h));
    // int top = getPixelY(ys1.get(h));
    // int right = getPixelX(xs2.get(h));
    // int bottom = getPixelY(ys2.get(h));
    // WORKING OPTION: draw all colored rectangles using exact float coordinates.
    float left   = (float)xs1.get(h) * (float)artWidth  / (float)gridSizeX;
    float top    = (float)ys1.get(h) * (float)artHeight / (float)gridSizeY;
    float right  = (float)xs2.get(h) * (float)artWidth  / (float)gridSizeX;
    float bottom = (float)ys2.get(h) * (float)artHeight / (float)gridSizeY;
    
    float width  = right - left;
    float height = bottom - top;
    
    int paletteIndex = rec_col.get(h);
    color c = activePalette[paletteIndex % activePalette.length];
    
    // crispEdges is essential, not cosmetic: it suppresses per-shape anti-aliasing
    // that otherwise leaves a background hairline at every shared tile boundary.
    // Verified across Firefox, Inkscape, CairoSVG, and arbitrary zoom/resize.
    // Fallback if a renderer ignores the hint: a tiny same-color stroke (~0.06–0.5).
    output.println("  <rect x=\"" + left + "\" y=\"" + top + "\" width=\"" + width + "\" height=\"" + height + "\" fill=\"#" + hex(c, 6) + "\" stroke=\"none\"" + " shape-rendering=\"crispEdges\"/>");
  }

  // Draw all grid lines as RECTANGLES using color from variable
  if (renderLines) {
    output.println("  <g fill=\"#" + hex(LINE_COLOR, 6) + "\" stroke=\"none\">");

    float halfThick = currentLineWeight / 2.0f;

    // Full vertical lines (boxes)
    for (int kk = 0; kk < A_add.size(); kk++) {
      float x = getX(A_add.get(kk));
      // Use floor for left, floor+1 for right to prevent gaps
      float left = (float)Math.floor(x - halfThick);
      float right = (float)Math.floor(x + halfThick) + 1;
      output.println("    <rect x=\"" + left + "\" y=\"0\" width=\"" + (right - left) + "\" height=\"" + artHeight + "\" fill=\"#" + hex(LINE_COLOR, 6) + "\" stroke=\"none\"/>");
    }

    // Full horizontal lines (boxes)
    for (int kk = 0; kk < B_add.size(); kk++) {
      float y = getY(B_add.get(kk));
      float top = (float)Math.floor(y - halfThick);
      float bottom = (float)Math.floor(y + halfThick) + 1;
      output.println("    <rect x=\"0\" y=\"" + top + "\" width=\"" + artWidth + "\" height=\"" + (bottom - top) + "\" fill=\"#" + hex(LINE_COLOR, 6) + "\" stroke=\"none\"/>");
    }

    // Segmented vertical lines (boxes)
    for (int kk = 0; kk < C_add.size(); kk++) {
      float x = getX(C_add.get(kk));
      float y1 = getY(C_st.get(kk));
      float y2 = getY(C_ed.get(kk));
      float left = (float)Math.floor(x - halfThick);
      float right = (float)Math.floor(x + halfThick) + 1;
      float top = (float)Math.floor(y1);
      float bottom = (float)Math.floor(y2) + 1;
      output.println("    <rect x=\"" + left + "\" y=\"" + top + "\" width=\"" + (right - left) + "\" height=\"" + (bottom - top) + "\" fill=\"#" + hex(LINE_COLOR, 6) + "\" stroke=\"none\"/>");
    }

    // Segmented horizontal lines (boxes)
    for (int kk = 0; kk < D_add.size(); kk++) {
      float x1 = getX(D_st.get(kk));
      float x2 = getX(D_ed.get(kk));
      float y = getY(D_add.get(kk));
      float left = (float)Math.floor(x1);
      float right = (float)Math.floor(x2) + 1;
      float top = (float)Math.floor(y - halfThick);
      float bottom = (float)Math.floor(y + halfThick) + 1;
      output.println("    <rect x=\"" + left + "\" y=\"" + top + "\" width=\"" + (right - left) + "\" height=\"" + (bottom - top) + "\" fill=\"#" + hex(LINE_COLOR, 6) + "\" stroke=\"none\"/>");
    }

    output.println("  </g>");
  }
  output.println("</svg>");
  output.flush();
  output.close();

  println("Saved SVG: " + filename);
}

// Wrapper to export both formats with the same base name;
// in all settings we do this it overrides export booleans, so no boolean checks:
void exportVariant() {
  String baseName = getExportFileBaseName();
  exportToPNG(baseName);
  exportToSVG(baseName);
}

// export PNG and SVG on keypress:
void keyPressed() {
  if (key == 's' || key == 'S') {
    exportVariant();  // Use wrapper for paired exports
    println("Manual export triggered via keyboard; PNG and SVG of current variant saved.");
  }
}
