import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;

// A Game of Consistency
// Dear Data piece about my table tennis, reads data/tabletennis.csv

// spiral layout
final float DAY_SPACING = 30;
final float SPIRAL_START_RADIUS = 14;
final float SPIRAL_MAX_RADIUS = 300;
final float SPIRAL_CENTRE_Y = 450;

// markers
final float MIN_MARKER_SIZE = 18;
final float MAX_MARKER_SIZE = 36;
final float LONGEST_SESSION_MINUTES = 180;
final float EARLIEST_HOUR = 1;
final float LATEST_HOUR = 22;
final float MAX_TINT = 0.35;
final float STACK_OFFSET = 9;

// zoom and pan
final float MIN_ZOOM = 0.5;
final float MAX_ZOOM = 3.5;
final float ZOOM_STEP = 1.1;

float zoomScale = 1.0;
float panX = 0;
float panY = 0;
boolean isPanning = false;
float lastMouseX;
float lastMouseY;

// plot panel
final float PANEL_X = 30;
final float PANEL_Y = 105;
final float PANEL_WIDTH = 840;
final float PANEL_HEIGHT = 745;

color backgroundColour = color(250, 242, 255);
color panelColour = color(255, 252, 255);
color inkColour = color(48, 39, 58);
color mutedColour = color(125, 112, 135);
color borderColour = color(220, 207, 230);
color accentColour = color(130, 90, 165);

color[] activityTypeColours = {
  color(120, 170, 255),
  color(255, 200, 80),
  color(255, 120, 140),
  color(130, 220, 150),
  color(190, 140, 255)
};

PFont normalFont;
PFont boldFont;
PFont smallFont;
PFont titleFont;

class Session {
  String activityType;
  String location;
  String startTime;
  String endTime;
  int durationMinutes;
  float startHour;
}

// remembers where a marker ended up on screen so hovering works
class MarkerHit {
  LocalDate date;
  Session session;
  float screenX;
  float screenY;
  float size;

  MarkerHit(LocalDate date, Session session, float screenX, float screenY, float size) {
    this.date = date;
    this.session = session;
    this.screenX = screenX;
    this.screenY = screenY;
    this.size = size;
  }
}

Table dataTable;
HashMap<LocalDate, ArrayList<Session>> sessionsByDate = new HashMap<LocalDate, ArrayList<Session>>();
ArrayList<String> activityTypeNames = new ArrayList<String>();
ArrayList<String> locationNames = new ArrayList<String>();
ArrayList<MarkerHit> markerHits = new ArrayList<MarkerHit>();

LocalDate firstDate;
LocalDate lastDate;
LocalDate hoveredDate = null;


void setup() {
  size(900, 980);
  noLoop();

  normalFont = createFont("Arial", 13);
  boldFont = createFont("Arial Bold", 14);
  smallFont = createFont("Arial", 9);
  titleFont = createFont("Arial Bold", 27);

  loadSessions();

  println("Activity types: " + activityTypeNames);
  println("Locations: " + locationNames);
  println("Sessions: " + dataTable.getRowCount());
  println("Days: " + sessionsByDate.size());

  redraw();
}


void loadSessions() {
  dataTable = loadTable("tabletennistimes.csv", "header");

  if (dataTable == null || dataTable.getRowCount() == 0) {
    println("Could not load data/tabletennistimes.csv");
    exit();
    return;
  }

  for (int rowIndex = 0; rowIndex < dataTable.getRowCount(); rowIndex++) {
    TableRow row = dataTable.getRow(rowIndex);
    LocalDate date = parseDayMonthYear(row.getString("Date"));

    Session session = new Session();
    session.activityType = row.getString("Activity_Type").trim();
    session.location = row.getString("Location").trim();
    session.startTime = row.getString("Start_Time").trim();
    session.endTime = row.getString("End_Time").trim();
    session.durationMinutes = int(trim(row.getString("Duration_Minutes")));
    session.startHour = parseHour(session.startTime);

    if (!sessionsByDate.containsKey(date)) {
      sessionsByDate.put(date, new ArrayList<Session>());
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


void draw() {
  background(backgroundColour);

  drawHeader();
  drawPlotBackground();

  markerHits.clear();

  int totalDays = (int) ChronoUnit.DAYS.between(firstDate, lastDate) + 1;

  // spread the rings out so the whole spiral roughly fills the panel
  float ringGap = max(DAY_SPACING, PI * SPIRAL_MAX_RADIUS * SPIRAL_MAX_RADIUS / (totalDays * DAY_SPACING));
  float radiusGrowthPerRadian = ringGap / TWO_PI;

  clipToPanel();

  pushMatrix();
  translate(width / 2 + panX, SPIRAL_CENTRE_Y + panY);
  scale(zoomScale);

  float spiralAngle = -HALF_PI;

  for (int dayIndex = 0; dayIndex < totalDays; dayIndex++) {
    float spiralRadius = SPIRAL_START_RADIUS + radiusGrowthPerRadian * (spiralAngle + HALF_PI);
    LocalDate date = firstDate.plusDays(dayIndex);

    drawDay(date, spiralAngle, spiralRadius);

    spiralAngle += DAY_SPACING / spiralRadius;
  }

  popMatrix();

  // border, legend and tooltip shouldn't be clipped by the panel
  noClip();

  drawPlotBorder();
  drawLegend();

  updateHoveredDate();

  if (hoveredDate != null) {
    clipToPanel();
    drawTooltip(hoveredDate);
    noClip();
  }
}


void clipToPanel() {
  clip((int) PANEL_X + 2, (int) PANEL_Y + 2, (int) PANEL_WIDTH - 4, (int) PANEL_HEIGHT - 4);
}


void drawHeader() {
  textAlign(LEFT, TOP);

  fill(inkColour);
  textFont(titleFont);
  text("A Game of Consistency", 40, 28);

  fill(mutedColour);
  textFont(normalFont);
  text("A visual record of my table tennis activity  |  June – December 2026", 42, 65);

  noStroke();
  fill(accentColour);
  rect(40, 89, 45, 3, 2);
}


void drawPlotBackground() {
  noStroke();
  fill(panelColour);
  rect(PANEL_X, PANEL_Y, PANEL_WIDTH, PANEL_HEIGHT, 18);
}


void drawPlotBorder() {
  noFill();
  stroke(borderColour);
  strokeWeight(1.5);
  rect(PANEL_X, PANEL_Y, PANEL_WIDTH, PANEL_HEIGHT, 18);
  noStroke();
}


void drawDay(LocalDate date, float spiralAngle, float spiralRadius) {
  pushMatrix();

  translate(spiralRadius * cos(spiralAngle), spiralRadius * sin(spiralAngle));
  rotate(spiralAngle + HALF_PI);

  ArrayList<Session> sessionsToday = sessionsByDate.get(date);

  if (sessionsToday != null) {
    for (int sessionIndex = 0; sessionIndex < sessionsToday.size(); sessionIndex++) {
      Session session = sessionsToday.get(sessionIndex);

      float markerOffset = (sessionIndex - (sessionsToday.size() - 1) / 2.0) * STACK_OFFSET;

      float markerSize = map(session.durationMinutes, 0, LONGEST_SESSION_MINUTES, MIN_MARKER_SIZE, MAX_MARKER_SIZE);
      markerSize = constrain(markerSize, MIN_MARKER_SIZE, MAX_MARKER_SIZE + 2);

      pushMatrix();
      translate(0, markerOffset);

      // where this marker lands on screen, including zoom and pan
      float screenX = width / 2 + panX
        + zoomScale * (spiralRadius * cos(spiralAngle) - cos(spiralAngle) * markerOffset);
      float screenY = SPIRAL_CENTRE_Y + panY
        + zoomScale * (spiralRadius * sin(spiralAngle) - sin(spiralAngle) * markerOffset);

      markerHits.add(new MarkerHit(date, session, screenX, screenY, markerSize * zoomScale));

      noStroke();
      fill(colourForSession(session));
      drawLocationShape(locationNames.indexOf(session.location), markerSize);

      popMatrix();
    }
  }

  drawDayLabel(date);

  popMatrix();
}


void drawDayLabel(LocalDate date) {
  textAlign(CENTER, CENTER);
  fill(inkColour);

  if (date.getDayOfMonth() == 1) {
    textFont(boldFont);
    text(1, 0, 0);

    String monthAbbreviation = date.getMonth().toString().substring(0, 3);
    textFont(smallFont);
    fill(accentColour);
    text(monthAbbreviation, 0, -22);
  } else {
    textFont(normalFont);
    text(date.getDayOfMonth(), 0, 0);
  }
}


// colour is the activity type, later start times are less washed out
color colourForSession(Session session) {
  int activityTypeIndex = max(activityTypeNames.indexOf(session.activityType), 0);
  color typeColour = activityTypeColours[activityTypeIndex % activityTypeColours.length];

  float whiteMixAmount = constrain(map(session.startHour, EARLIEST_HOUR, LATEST_HOUR, MAX_TINT, 0), 0, MAX_TINT);

  return lerpColor(typeColour, color(255), whiteMixAmount);
}


// circle, square or triangle depending on the location
void drawLocationShape(int locationIndex, float markerSize) {
  float halfMarkerSize = markerSize / 2;

  switch (max(locationIndex, 0) % 3) {
    case 0:
      ellipse(0, 0, markerSize, markerSize);
      break;
    case 1:
      rect(-halfMarkerSize, -halfMarkerSize, markerSize, markerSize);
      break;
    default:
      triangle(0, -markerSize * 0.6,
               -markerSize * 0.55, markerSize * 0.45,
               markerSize * 0.55, markerSize * 0.45);
      break;
  }
}


void updateHoveredDate() {
  hoveredDate = null;

  // only hover inside the plot panel
  if (mouseX < PANEL_X || mouseX > PANEL_X + PANEL_WIDTH
      || mouseY < PANEL_Y || mouseY > PANEL_Y + PANEL_HEIGHT) {
    return;
  }

  float closestMarkerDistance = Float.MAX_VALUE;

  for (MarkerHit marker : markerHits) {
    float markerDistance = dist(mouseX, mouseY, marker.screenX, marker.screenY);

    if (markerDistance < marker.size / 2 + 5 && markerDistance < closestMarkerDistance) {
      closestMarkerDistance = markerDistance;
      hoveredDate = marker.date;
    }
  }
}


void drawTooltip(LocalDate date) {
  ArrayList<Session> sessionsToday = sessionsByDate.get(date);

  if (sessionsToday == null || sessionsToday.size() == 0) {
    return;
  }

  float tooltipWidth = 310;
  float tooltipHeight = 72 + sessionsToday.size() * 58;

  float tooltipX = mouseX + 18;
  float tooltipY = mouseY + 18;

  // flip to the other side of the cursor if it would run off the window
  if (tooltipX + tooltipWidth > width - 10) {
    tooltipX = mouseX - tooltipWidth - 18;
  }
  if (tooltipY + tooltipHeight > height - 10) {
    tooltipY = height - tooltipHeight - 10;
  }

  tooltipX = constrain(tooltipX, 10, width - tooltipWidth - 10);
  tooltipY = constrain(tooltipY, 10, height - tooltipHeight - 10);

  fill(255);
  stroke(borderColour);
  strokeWeight(1.2);
  rect(tooltipX, tooltipY, tooltipWidth, tooltipHeight, 12);
  noStroke();

  fill(inkColour);
  textFont(boldFont);
  textAlign(LEFT, TOP);

  String formattedDate = date.getDayOfWeek().toString() + ", "
    + date.getDayOfMonth() + " "
    + date.getMonth().toString() + " "
    + date.getYear();
  text(formattedDate, tooltipX + 15, tooltipY + 13);

  fill(mutedColour);
  textFont(smallFont);
  text(sessionsToday.size() + " session(s) recorded", tooltipX + 15, tooltipY + 36);

  float sessionY = tooltipY + 61;

  for (Session session : sessionsToday) {
    int activityTypeIndex = max(activityTypeNames.indexOf(session.activityType), 0);

    fill(activityTypeColours[activityTypeIndex % activityTypeColours.length]);
    ellipse(tooltipX + 20, sessionY + 8, 11, 11);

    fill(inkColour);
    textFont(boldFont);
    textAlign(LEFT, TOP);
    text(session.activityType, tooltipX + 34, sessionY);

    fill(mutedColour);
    textFont(normalFont);
    text(session.location, tooltipX + 34, sessionY + 18);

    textFont(smallFont);
    text(session.startTime + " - " + session.endTime + "  |  " + session.durationMinutes + " minutes",
         tooltipX + 34, sessionY + 37);

    sessionY += 58;
  }
}


void drawLegend() {
  float legendY = 880;

  noStroke();
  fill(panelColour);
  rect(30, 870, 840, 95, 14);

  fill(inkColour);
  textFont(boldFont);
  textAlign(LEFT, TOP);
  text("HOW TO READ THE DATA", 50, legendY);

  // colours for activity types
  float legendX = 50;
  float legendItemY = legendY + 28;

  textFont(smallFont);
  textAlign(LEFT, CENTER);

  for (int activityTypeIndex = 0; activityTypeIndex < activityTypeNames.size(); activityTypeIndex++) {
    fill(activityTypeColours[activityTypeIndex % activityTypeColours.length]);
    ellipse(legendX + 5, legendItemY, 11, 11);

    fill(inkColour);
    text(activityTypeNames.get(activityTypeIndex), legendX + 16, legendItemY);

    legendX += 125;
  }

  // shapes for locations
  legendX = 50;
  legendItemY = legendY + 52;

  for (int locationIndex = 0; locationIndex < locationNames.size(); locationIndex++) {
    pushMatrix();
    translate(legendX + 5, legendItemY);
    fill(150);
    drawLocationShape(locationIndex, 11);
    popMatrix();

    fill(inkColour);
    text(locationNames.get(locationIndex), legendX + 16, legendItemY);

    legendX += 125;
  }

  fill(mutedColour);
  text("SIZE = DURATION     SHADE = START TIME     SHAPE = LOCATION", 500, legendY + 29);
  text("Scroll to zoom  |  Middle-click + drag to pan", 500, legendY + 45);
  text("Press 0 to reset the view  |  Hover over a marker for details", 500, legendY + 60);
}


void mouseWheel(processing.event.MouseEvent event) {
  float zoomFactor = pow(ZOOM_STEP, -event.getCount());

  zoomScale *= zoomFactor;
  zoomScale = constrain(zoomScale, MIN_ZOOM, MAX_ZOOM);

  redraw();
}


void mousePressed() {
  if (mouseButton == CENTER && abs(zoomScale - 1.0) > 0.001) {
    isPanning = true;
    lastMouseX = mouseX;
    lastMouseY = mouseY;
  }
}


void mouseDragged() {
  if (isPanning) {
    panX += mouseX - lastMouseX;
    panY += mouseY - lastMouseY;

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


void mouseMoved() {
  redraw();
}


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

  zoomScale = constrain(zoomScale, MIN_ZOOM, MAX_ZOOM);

  redraw();
}


// "19:30:00" or "19:30" -> 19.5
float parseHour(String startTimeText) {
  String[] timeParts = split(startTimeText.trim(), ':');
  return int(trim(timeParts[0])) + int(trim(timeParts[1])) / 60.0;
}


// DD/MM/YYYY -> LocalDate
LocalDate parseDayMonthYear(String dateText) {
  String[] dateParts = split(dateText.trim(), '/');

  int day = int(dateParts[0]);
  int month = int(dateParts[1]);
  int year = int(dateParts[2]);

  return LocalDate.of(year, month, day);
}
