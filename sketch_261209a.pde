
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;

// =====================================================
// A GAME OF CONSISTENCY
// Table Tennis Dear Data Visualisation
//
// CSV location: data/tabletennis.csv
// =====================================================


// ---------- Spiral settings ----------

final float DAY_SPACING          = 30;
final float SPIRAL_START_RADIUS  = 14;
final float SPIRAL_MAX_RADIUS    = 300;
final float SPIRAL_CENTRE_Y      = 450;

final float MIN_MARKER_SIZE      = 18;
final float MAX_MARKER_SIZE      = 36;
final float LONGEST_SESSION_MINS = 180;

final float EARLIEST_HOUR        = 1;
final float LATEST_HOUR          = 22;
final float MAX_TINT             = 0.35;

final float STACK_OFFSET         = 9;


// ---------- Zoom settings ----------

float zoomScale = 1.0;

final float MIN_ZOOM = 0.5;
final float MAX_ZOOM = 3.5;
final float ZOOM_STEP = 1.1;


// ---------- Pan settings ----------

boolean isPanning = false;

float lastMouseX;
float lastMouseY;

float panX = 0;
float panY = 0;


// ---------- Design settings ----------

final float PANEL_X = 30;
final float PANEL_Y = 105;
final float PANEL_W = 840;
final float PANEL_H = 745;

color backgroundColour = color(250, 242, 255);
color panelColour      = color(255, 252, 255);
color inkColour        = color(48, 39, 58);
color mutedColour      = color(125, 112, 135);
color borderColour     = color(220, 207, 230);
color accentColour     = color(130, 90, 165);


// ---------- Fonts ----------

PFont normalFont;
PFont boldFont;
PFont smallFont;
PFont titleFont;


// =====================================================
// DATA CLASSES
// =====================================================

class Session {
  String activityType;
  String location;

  String startTime;
  String endTime;

  int durationMinutes;
  float startHour;
}


class MarkerHit {
  LocalDate date;
  Session session;

  float x;
  float y;
  float size;

  MarkerHit(
    LocalDate date,
    Session session,
    float x,
    float y,
    float size
  ) {
    this.date = date;
    this.session = session;
    this.x = x;
    this.y = y;
    this.size = size;
  }
}


// =====================================================
// DATA VARIABLES
// =====================================================

Table dataTable;

HashMap<LocalDate, ArrayList<Session>> sessionsByDate =
  new HashMap<LocalDate, ArrayList<Session>>();

ArrayList<String> activityTypeNames =
  new ArrayList<String>();

ArrayList<String> locationNames =
  new ArrayList<String>();

ArrayList<MarkerHit> markerHits =
  new ArrayList<MarkerHit>();

LocalDate firstDate;
LocalDate lastDate;

LocalDate hoveredDate = null;


// ---------- Activity colours ----------

color[] activityTypeColours = {
  color(120, 170, 255),
  color(255, 200, 80),
  color(255, 120, 140),
  color(130, 220, 150),
  color(190, 140, 255)
};


// =====================================================
// SETUP
// =====================================================

void setup() {
  size(900, 980);

  noLoop();

  normalFont = createFont("Arial", 13);
  boldFont   = createFont("Arial Bold", 14);
  smallFont  = createFont("Arial", 9);
  titleFont  = createFont("Arial Bold", 27);

  loadSessions();

  println("Activity types: " + activityTypeNames);
  println("Locations: " + locationNames);

  if (dataTable != null) {
    println("Sessions: " + dataTable.getRowCount());
    println("Days: " + sessionsByDate.size());
  }

  redraw();
}


// =====================================================
// LOAD CSV
// =====================================================

void loadSessions() {

  dataTable = loadTable("tabletennis.csv", "header");

  if (dataTable == null || dataTable.getRowCount() == 0) {
    println("ERROR: Could not load data/tabletennis.csv");
    exit();
    return;
  }

  for (int i = 0; i < dataTable.getRowCount(); i++) {

    TableRow row = dataTable.getRow(i);

    LocalDate date =
      parseDayMonthYear(row.getString("Date"));

    Session session = new Session();

    session.activityType =
      row.getString("Activity_Type").trim();

    session.location =
      row.getString("Location").trim();

    session.startTime =
      row.getString("Start_Time").trim();

    session.endTime =
      row.getString("End_Time").trim();

    session.durationMinutes =
      int(trim(row.getString("Duration_Minutes")));

    session.startHour =
      parseHour(session.startTime);

    if (!sessionsByDate.containsKey(date)) {
      sessionsByDate.put(
        date,
        new ArrayList<Session>()
      );
    }

    sessionsByDate.get(date).add(session);

    if (!activityTypeNames.contains(session.activityType)) {
      activityTypeNames.add(session.activityType);
    }

    if (!locationNames.contains(session.location)) {
      locationNames.add(session.location);
    }

    if (firstDate == null || date.isBefore(firstDate)) {
      firstDate = date;
    }

    if (lastDate == null || date.isAfter(lastDate)) {
      lastDate = date;
    }
  }
}


// =====================================================
// MAIN DRAW
// =====================================================

void draw() {

  background(backgroundColour);

  drawHeader();
  drawPlotBackground();

  markerHits.clear();

  int totalDays =
    (int) ChronoUnit.DAYS.between(firstDate, lastDate) + 1;

  float ringGap = max(
    DAY_SPACING,
    PI * SPIRAL_MAX_RADIUS * SPIRAL_MAX_RADIUS
    / (totalDays * DAY_SPACING)
  );

  float radiusGrowthPerRadian = ringGap / TWO_PI;

  clip(
  (int)PANEL_X + 2,
  (int)PANEL_Y + 2,
  (int)PANEL_W - 4,
  (int)PANEL_H - 4
);

pushMatrix();

translate(
  width / 2 + panX,
  SPIRAL_CENTRE_Y + panY
);

scale(zoomScale);

float angle = -HALF_PI;

for (int dayNumber = 0;
     dayNumber < totalDays;
     dayNumber++) {

  float radius =
    SPIRAL_START_RADIUS
    + radiusGrowthPerRadian * (angle + HALF_PI);

  LocalDate date = firstDate.plusDays(dayNumber);

  drawDay(date, angle, radius);

  angle += DAY_SPACING / radius;
}

popMatrix();

// Disable clipping before drawing the border, legend and tooltip.
noClip();

drawPlotBorder();
drawLegend();

updateHoveredDate();

// Draw tooltip, clipped to the plot panel.
if (hoveredDate != null) {
  clip(
    (int)PANEL_X + 2,
    (int)PANEL_Y + 2,
    (int)PANEL_W - 4,
    (int)PANEL_H - 4
  );

  drawTooltip(hoveredDate);

  noClip();
}
}

// =====================================================
// HEADER
// =====================================================

void drawHeader() {

  textAlign(LEFT, TOP);

  fill(inkColour);
  textFont(titleFont);

  text(
    "A Game of Consistency",
    40,
    28
  );

  fill(mutedColour);
  textFont(normalFont);

  text(
    "A visual record of my table tennis activity  |  June – December 2026",
    42,
    65
  );

  noStroke();
  fill(accentColour);

  rect(
    40,
    89,
    45,
    3,
    2
  );
}


// =====================================================
// PLOT BACKGROUND AND BORDER
// =====================================================

void drawPlotBackground() {

  noStroke();

  fill(panelColour);

  rect(
    PANEL_X,
    PANEL_Y,
    PANEL_W,
    PANEL_H,
    18
  );
}


void drawPlotBorder() {

  noFill();

  stroke(borderColour);
  strokeWeight(1.5);

  rect(
    PANEL_X,
    PANEL_Y,
    PANEL_W,
    PANEL_H,
    18
  );

  noStroke();
}


// =====================================================
// DRAW INDIVIDUAL DAY
// =====================================================

void drawDay(
  LocalDate date,
  float angle,
  float radius
) {

  pushMatrix();

  translate(
    radius * cos(angle),
    radius * sin(angle)
  );

  rotate(angle + HALF_PI);

  ArrayList<Session> sessionsToday =
    sessionsByDate.get(date);

  if (sessionsToday != null) {

    for (int i = 0; i < sessionsToday.size(); i++) {

      Session session = sessionsToday.get(i);

      float offset =
        (i - (sessionsToday.size() - 1) / 2.0)
        * STACK_OFFSET;

      float markerSize = map(
        session.durationMinutes,
        0,
        LONGEST_SESSION_MINS,
        MIN_MARKER_SIZE,
        MAX_MARKER_SIZE
      );

      markerSize = constrain(
        markerSize,
        MIN_MARKER_SIZE,
        MAX_MARKER_SIZE + 2
      );

      pushMatrix();

      translate(0, offset);

      // Screen coordinates include zoom and pan.
      float screenX =
        width / 2 + panX
        + zoomScale * (
          radius * cos(angle)
          - cos(angle) * offset
        );

      float screenY =
        SPIRAL_CENTRE_Y + panY
        + zoomScale * (
          radius * sin(angle)
          - sin(angle) * offset
        );

      markerHits.add(
        new MarkerHit(
          date,
          session,
          screenX,
          screenY,
          markerSize * zoomScale
        )
      );

      noStroke();

      fill(colourForSession(session));

      drawLocationShape(
        locationNames.indexOf(session.location),
        markerSize
      );

      popMatrix();
    }
  }

  drawDayLabel(date);

  popMatrix();
}


// =====================================================
// DAY LABELS
// =====================================================

void drawDayLabel(LocalDate date) {

  textAlign(CENTER, CENTER);

  fill(inkColour);

  if (date.getDayOfMonth() == 1) {

    textFont(boldFont);

    text(
      1,
      0,
      0
    );

    String monthAbbreviation =
      date.getMonth().toString().substring(0, 3);

    textFont(smallFont);

    fill(accentColour);

    text(
      monthAbbreviation,
      0,
      -22
    );

  } else {

    textFont(normalFont);

    text(
      date.getDayOfMonth(),
      0,
      0
    );
  }
}


// =====================================================
// ACTIVITY COLOUR
// =====================================================

color colourForSession(Session session) {

  int typeIndex = max(
    activityTypeNames.indexOf(session.activityType),
    0
  );

  color typeColour =
    activityTypeColours[
      typeIndex % activityTypeColours.length
    ];

  float whiteMixed = constrain(
    map(
      session.startHour,
      EARLIEST_HOUR,
      LATEST_HOUR,
      MAX_TINT,
      0
    ),
    0,
    MAX_TINT
  );

  return lerpColor(
    typeColour,
    color(255),
    whiteMixed
  );
}


// =====================================================
// LOCATION SHAPES
// =====================================================

void drawLocationShape(
  int locationIndex,
  float markerSize
) {

  float half = markerSize / 2;

  switch (max(locationIndex, 0) % 3) {

    case 0:

      ellipse(
        0,
        0,
        markerSize,
        markerSize
      );

      break;

    case 1:

      rect(
        -half,
        -half,
        markerSize,
        markerSize,
        7
      );

      break;

    default:

      triangle(
        0,
        -markerSize * 0.6,

        -markerSize * 0.55,
        markerSize * 0.45,

        markerSize * 0.55,
        markerSize * 0.45
      );

      break;
  }
}


// =====================================================
// HOVER DETECTION
// =====================================================

void updateHoveredDate() {

  hoveredDate = null;

  float closestDistance = Float.MAX_VALUE;

  // Only allow hovering inside the plot panel.
  if (mouseX < PANEL_X || mouseX > PANEL_X + PANEL_W ||
      mouseY < PANEL_Y || mouseY > PANEL_Y + PANEL_H) {
    return;
  }

  for (MarkerHit marker : markerHits) {

    float distance = dist(
      mouseX,
      mouseY,
      marker.x,
      marker.y
    );

    if (
      distance < marker.size / 2 + 5
      && distance < closestDistance
    ) {

      closestDistance = distance;
      hoveredDate = marker.date;
    }
  }
}


// =====================================================
// TOOLTIP
// =====================================================

void drawTooltip(LocalDate date) {

  ArrayList<Session> sessionsToday =
    sessionsByDate.get(date);

  if (
    sessionsToday == null
    || sessionsToday.size() == 0
  ) {
    return;
  }

  float panelWidth = 310;
  float panelHeight = 72 + sessionsToday.size() * 58;

  float panelX = mouseX + 18;
  float panelY = mouseY + 18;

  if (panelX + panelWidth > width - 10) {
    panelX = mouseX - panelWidth - 18;
  }

  if (panelY + panelHeight > height - 10) {
    panelY = height - panelHeight - 10;
  }

  panelX = constrain(
    panelX,
    10,
    width - panelWidth - 10
  );

  panelY = constrain(
    panelY,
    10,
    height - panelHeight - 10
  );

  // Tooltip background.
  fill(255);

  stroke(borderColour);
  strokeWeight(1.2);

  rect(
    panelX,
    panelY,
    panelWidth,
    panelHeight,
    12
  );

  noStroke();

  // Date heading.
  fill(inkColour);
  textFont(boldFont);
  textAlign(LEFT, TOP);

  String dateLabel =
    date.getDayOfWeek().toString() + ", "
    + date.getDayOfMonth() + " "
    + date.getMonth().toString() + " "
    + date.getYear();

  text(
    dateLabel,
    panelX + 15,
    panelY + 13
  );

  fill(mutedColour);
  textFont(smallFont);

  text(
    sessionsToday.size() + " session(s) recorded",
    panelX + 15,
    panelY + 36
  );

  // Individual sessions.
  float y = panelY + 61;

  for (Session session : sessionsToday) {

    int typeIndex = max(
      activityTypeNames.indexOf(session.activityType),
      0
    );

    fill(
      activityTypeColours[
        typeIndex % activityTypeColours.length
      ]
    );

    ellipse(
      panelX + 20,
      y + 8,
      11,
      11
    );

    fill(inkColour);
    textFont(boldFont);
    textAlign(LEFT, TOP);

    text(
      session.activityType,
      panelX + 34,
      y
    );

    fill(mutedColour);
    textFont(normalFont);

    text(
      session.location,
      panelX + 34,
      y + 18
    );

    textFont(smallFont);

    text(
      session.startTime + " - " + session.endTime
      + "  |  " + session.durationMinutes + " minutes",
      panelX + 34,
      y + 37
    );

    y += 58;
  }
}


// =====================================================
// LEGEND
// =====================================================

void drawLegend() {

  float legendY = 880;

  // Legend panel.
  noStroke();

  fill(panelColour);

  rect(
    30,
    870,
    840,
    95,
    14
  );

  // Heading.
  fill(inkColour);

  textFont(boldFont);
  textAlign(LEFT, TOP);

  text(
    "HOW TO READ THE DATA",
    50,
    legendY
  );

  // Activity colour legend.
  float x = 50;
  float y = legendY + 28;

  textFont(smallFont);
  textAlign(LEFT, CENTER);

  for (int i = 0; i < activityTypeNames.size(); i++) {

    fill(
      activityTypeColours[
        i % activityTypeColours.length
      ]
    );

    ellipse(
      x + 5,
      y,
      11,
      11
    );

    fill(inkColour);

    text(
      activityTypeNames.get(i),
      x + 16,
      y
    );

    x += 125;
  }

  // Location shape legend.
  x = 50;
  y = legendY + 52;

  for (int i = 0; i < locationNames.size(); i++) {

    pushMatrix();

    translate(
      x + 5,
      y
    );

    fill(150);

    drawLocationShape(i, 11);

    popMatrix();

    fill(inkColour);

    text(
      locationNames.get(i),
      x + 16,
      y
    );

    x += 125;
  }

  // Instructions.
  fill(mutedColour);

  text(
    "SIZE = DURATION     SHADE = START TIME     SHAPE = LOCATION",
    500,
    legendY + 29
  );

  text(
    "Scroll to zoom  |  Middle-click + drag to pan",
    500,
    legendY + 45
  );

  text(
    "Press 0 to reset the view  |  Hover over a marker for details",
    500,
    legendY + 60
  );
}


// =====================================================
// ZOOM
// =====================================================

void mouseWheel(processing.event.MouseEvent event) {

  float zoomFactor = pow(
    ZOOM_STEP,
    -event.getCount()
  );

  zoomScale *= zoomFactor;

  zoomScale = constrain(
    zoomScale,
    MIN_ZOOM,
    MAX_ZOOM
  );

  redraw();
}


// =====================================================
// PANNING
// =====================================================

void mousePressed() {

  if (
    mouseButton == CENTER
    && abs(zoomScale - 1.0) > 0.001
  ) {

    isPanning = true;

    lastMouseX = mouseX;
    lastMouseY = mouseY;
  }
}


void mouseDragged() {

  if (isPanning) {

    float dx = mouseX - lastMouseX;
    float dy = mouseY - lastMouseY;

    panX += dx;
    panY += dy;

    lastMouseX = mouseX;
    lastMouseY = mouseY;
  }

  redraw();
}


void mouseReleased() {

  if (mouseButton == CENTER) {
    isPanning = false;
  }
}


// =====================================================
// MOUSE MOVEMENT
// =====================================================

void mouseMoved() {
  redraw();
}


// =====================================================
// KEYBOARD
// =====================================================

void keyPressed() {

  if (key == '+' || key == '=') {

    zoomScale *= ZOOM_STEP;

  } else if (key == '-') {

    zoomScale /= ZOOM_STEP;

  } else if (key == '0') {

    zoomScale = 1.0;

    panX = 0;
    panY = 0;
  }

  zoomScale = constrain(
    zoomScale,
    MIN_ZOOM,
    MAX_ZOOM
  );

  redraw();
}


// =====================================================
// PARSING
// =====================================================

// Converts "19:30:00" or "19:30" into 19.5.
float parseHour(String timeText) {

  String[] parts = split(
    timeText.trim(),
    ':'
  );

  return int(trim(parts[0]))
    + int(trim(parts[1])) / 60.0;
}


// Converts DD/MM/YYYY into LocalDate.
LocalDate parseDayMonthYear(String dateText) {

  String[] parts = split(
    dateText.trim(),
    '/'
  );

  int day   = int(parts[0]);
  int month = int(parts[1]);
  int year  = int(parts[2]);

  return LocalDate.of(
    year,
    month,
    day
  );
}