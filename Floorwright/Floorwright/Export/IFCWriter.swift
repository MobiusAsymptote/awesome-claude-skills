import Foundation
import simd

/// Writes an IFC4 (STEP, ISO-10303-21) file.
///
/// Scope of this first version:
/// - Project, site, building, and one storey ("Level 1").
/// - Every element is a triangulated face set (walls, doors, windows, openings, objects).
/// - Length unit is declared as the international foot, with coordinates in feet.
/// - Coordinates are converted to IFC's Z-up frame: IFC = (x, -z, y) of the project frame.
/// - IfcSpace (rooms as spaces) is not written yet; room names are stored on element names.
enum IFCWriter {
    static func document(project: ScanProject, boxes: [ExportBox]) -> String {
        var w = StepWriter()

        // Units: feet, declared as a conversion-based unit on top of metres.
        let metre = w.add("IFCSIUNIT($,.LENGTHUNIT.,$,.METRE.)")
        let factor = w.add("IFCMEASUREWITHUNIT(IFCRATIOMEASURE(0.3048),\(metre))")
        let dimensions = w.add("IFCDIMENSIONALEXPONENTS(1,0,0,0,0,0,0)")
        let foot = w.add("IFCCONVERSIONBASEDUNIT(\(dimensions),.LENGTHUNIT.,'FOOT',\(factor))")
        let units = w.add("IFCUNITASSIGNMENT((\(foot)))")

        // Geometric context. Geometry is already rotated so north is +Y in IFC, so TrueNorth is (0,1).
        let origin = w.add("IFCCARTESIANPOINT((0.,0.,0.))")
        let axis = w.add("IFCAXIS2PLACEMENT3D(\(origin),$,$)")
        let trueNorth = w.add("IFCDIRECTION((0.,1.))")
        let context = w.add("IFCGEOMETRICREPRESENTATIONCONTEXT($,'Model',3,1.E-05,\(axis),\(trueNorth))")

        let projectRef = w.add("IFCPROJECT(\(newGUID()),$,\(step(project.name)),$,$,$,$,(\(context)),\(units))")
        let placement = w.add("IFCLOCALPLACEMENT($,\(axis))")
        let site = w.add("IFCSITE(\(newGUID()),$,'Site',$,$,\(placement),$,$,.ELEMENT.,$,$,$,$,$)")
        let building = w.add("IFCBUILDING(\(newGUID()),$,'Building',$,$,\(placement),$,$,.ELEMENT.,$,$,$)")
        let storey = w.add("IFCBUILDINGSTOREY(\(newGUID()),$,'Level 1',$,$,\(placement),$,$,.ELEMENT.,0.)")
        _ = w.add("IFCRELAGGREGATES(\(newGUID()),$,$,$,\(projectRef),(\(site)))")
        _ = w.add("IFCRELAGGREGATES(\(newGUID()),$,$,$,\(site),(\(building)))")
        _ = w.add("IFCRELAGGREGATES(\(newGUID()),$,$,$,\(building),(\(storey)))")

        var elements: [String] = []
        for (index, box) in boxes.enumerated() {
            let coordinates = box.corners.map(ifcPoint)
            let coordList = "(" + coordinates
                .map { "(\(formatNumber($0.x)),\(formatNumber($0.y)),\(formatNumber($0.z)))" }
                .joined(separator: ",") + ")"
            let pointList = w.add("IFCCARTESIANPOINTLIST3D(\(coordList))")

            let faces = "(" + box.triangles
                .map { "(\($0.0 + 1),\($0.1 + 1),\($0.2 + 1))" }
                .joined(separator: ",") + ")"
            let faceSet = w.add("IFCTRIANGULATEDFACESET(\(pointList),$,.T.,\(faces),$)")
            let shape = w.add("IFCSHAPEREPRESENTATION(\(context),'Body','Tessellation',(\(faceSet)))")
            let productShape = w.add("IFCPRODUCTDEFINITIONSHAPE($,$,(\(shape)))")

            let name = step("\(box.room) - \(box.label) \(index + 1)")
            let guid = newGUID()
            let entity: String
            switch box.kind {
            case .wall:
                entity = "IFCWALL(\(guid),$,\(name),$,$,\(placement),\(productShape),$,.STANDARD.)"
            case .door:
                entity = "IFCDOOR(\(guid),$,\(name),$,$,\(placement),\(productShape),$,$,$,$,$,$)"
            case .window:
                entity = "IFCWINDOW(\(guid),$,\(name),$,$,\(placement),\(productShape),$,$,$,$,$,$)"
            case .opening:
                entity = "IFCOPENINGELEMENT(\(guid),$,\(name),$,$,\(placement),\(productShape),$,.OPENING.)"
            case .object:
                entity = "IFCFURNISHINGELEMENT(\(guid),$,\(name),$,$,\(placement),\(productShape),$)"
            }
            elements.append(w.add(entity))
        }

        if !elements.isEmpty {
            _ = w.add("IFCRELCONTAINEDINSPATIALSTRUCTURE(\(newGUID()),$,$,$,(\(elements.joined(separator: ","))),\(storey))")
        }

        let stamp = ISO8601DateFormatter().string(from: Date())
        let fileName = project.name.replacingOccurrences(of: "'", with: "")
        var lines: [String] = [
            "ISO-10303-21;",
            "HEADER;",
            "FILE_DESCRIPTION(('ViewDefinition [CoordinationView]'),'2;1');",
            "FILE_NAME('\(fileName).ifc','\(stamp)',(''),(''),'','Floorwright','');",
            "FILE_SCHEMA(('IFC4'));",
            "ENDSEC;",
            "DATA;",
        ]
        lines += w.lines
        lines += ["ENDSEC;", "END-ISO-10303-21;"]
        return lines.joined(separator: "\n") + "\n"
    }

    /// Project frame (Y up, north = -Z) to IFC frame (Z up, north = +Y), in feet.
    private static func ifcPoint(_ p: SIMD3<Float>) -> SIMD3<Float> {
        SIMD3(p.x, -p.z, p.y) * feetPerMeter
    }

    private static func step(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "''") + "'"
    }

    /// IFC GlobalId: a UUID compressed to 22 characters in IFC's base-64 alphabet, quoted.
    private static func newGUID() -> String {
        var bytes = withUnsafeBytes(of: UUID().uuid) { Array($0) }
        let alphabet = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ_abcdefghijklmnopqrstuvwxyz$")
        var chars = [Character](repeating: "0", count: 22)
        for i in stride(from: 21, through: 0, by: -1) {
            var remainder = 0
            for j in 0..<bytes.count {
                let current = remainder * 256 + Int(bytes[j])
                bytes[j] = UInt8(current / 64)
                remainder = current % 64
            }
            chars[i] = alphabet[remainder]
        }
        return "'" + String(chars) + "'"
    }
}

/// Accumulates numbered STEP entities (#1, #2, ...).
private struct StepWriter {
    private(set) var lines: [String] = []
    private var counter = 0

    mutating func add(_ entity: String) -> String {
        counter += 1
        lines.append("#\(counter)=\(entity);")
        return "#\(counter)"
    }
}
