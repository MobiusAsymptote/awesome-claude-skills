# Floorwright

Scan rooms with the iPhone or iPad LiDAR scanner, name them, and export the result as IFC, DXF, STL, or Collada. Projects sync through iCloud Drive.

Runs on iPhone and iPad, iOS 17 or later, on a device with LiDAR (iPhone 12 Pro or later, iPad Pro 2020 or later).

## Status

This is a first scaffold. It has not been compiled or run yet, because the code was written on a Linux machine without Xcode. Expect a round of compile fixes on the first build.

| Area | State |
|---|---|
| Projects, iCloud Drive storage (JSON per project) | Written |
| Room scan with Apple RoomPlan, then name the room | Written |
| Walls, doors, windows, openings, and objects stored per room | Written |
| Export: IFC (IFC4, feet, Z-up), DXF plan (feet, north up), STL, Collada | Written |
| Revit (RVT) | Via IFC: open the IFC in Revit. Native RVT export is not planned. |
| Live coverage heatmap (red = thin, green = solid), with a toggle | Written, untested on device. Depends on mesh anchors being available through RoomPlan's AR session. |
| Live scan overlays: object labels, corner/edge markers | Not yet |
| Doorway auto-detect between rooms | Not yet |
| Joining rooms into one coordinate system (ARKit world map) | Not yet |
| GPS building anchor | Not yet |
| True north from the compass (`northOffsetDegrees` is 0 for now) | Not yet |
| Area and volume, measurement tool, PDF floor plan, photo tagging | Not yet |
| IfcSpace (rooms as IFC spaces) | Not yet; room names are on element names |

## Set up

1. On a Mac, install XcodeGen: `brew install xcodegen`.
2. In `project.yml`, change `com.example.floorwright` and `iCloud.com.example.floorwright` to your own identifiers, and set `DEVELOPMENT_TEAM` to your Team ID. Use the same bundle ID and iCloud container in the Apple Developer portal, and enable iCloud Documents for that bundle ID.
3. Generate the project: `cd Floorwright && xcodegen generate`.
4. Open `Floorwright.xcodeproj`, pick your LiDAR device, and run.

Without an iCloud account signed in on the device, projects are stored locally and the app says so.

## Layout

```
Floorwright/
  App/            App entry point
  Model/          Stored project, room, and element types; export geometry
  Scanning/       RoomPlan capture controller and conversion to stored elements
  Storage/        Project store (iCloud Drive, local fallback)
  Export/         Exporters: IFC, DXF, STL, Collada
  Views/          Project list, project detail, scan sheet
```

## Units and coordinates

- Stored in meters, RoomPlan's local frame (Y up).
- Exports use feet.
- The project frame has north at -Z. The first scan's forward direction is taken as north until the compass value is captured.
- IFC uses Z up, so IFC = (x, -z, y) in the project frame.
- The DXF plan is X east, Y north.

## Notes on the exporters

- Only the clean parametric model is exported. Walls, openings, and objects are boxes built from RoomPlan's dimensions. No raw scan mesh is included, per the design decision.
- STL and Collada therefore show simplified boxes, not the true surface shapes.
- IFC elements are triangulated face sets (`IFCTRIANGULATEDFACESET`), not extruded profiles. This keeps the writer simple. Revit imports these, but they are less editable than native wall types.

## Next steps

Order I'd suggest, once the first build works on your device:
1. Validate RoomPlan results on your own rooms, and check the IFC import in Revit.
2. Capture the compass heading on the first scan for true north.
3. Test the coverage heatmap on a device. If no mesh anchors appear, the fallback is depth-based sampling. Then corner/edge overlays on the live scan.
4. Room-to-room joining with an ARKit world map, then doorway auto-detect.
5. Area, volume, measurement, and the PDF floor plan.
