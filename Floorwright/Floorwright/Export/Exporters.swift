import Foundation
import simd

enum ExportFormat: String, CaseIterable, Identifiable {
    case ifc, dxf, stl, dae

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ifc: return "IFC (open BIM; open in Revit for RVT)"
        case .dxf: return "DXF floor plan (AutoCAD and others)"
        case .stl: return "STL mesh (3D printing, CAD)"
        case .dae: return "Collada (3D scene)"
        }
    }

    var fileExtension: String { rawValue }
}

enum ExportService {
    /// Writes the project to a temporary file in the requested format and returns its URL.
    static func write(_ project: ScanProject, format: ExportFormat) throws -> URL {
        let boxes = project.exportBoxes()
        let text: String
        switch format {
        case .ifc: text = IFCWriter.document(project: project, boxes: boxes)
        case .dxf: text = DXFWriter.document(boxes: boxes)
        case .stl: text = STLWriter.document(name: project.name, boxes: boxes)
        case .dae: text = ColladaWriter.document(name: project.name, boxes: boxes)
        }
        let base = String(project.name.map { $0.isLetter || $0.isNumber ? $0 : "-" })
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(base).\(format.fileExtension)")
        try text.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}

// MARK: - DXF (plan view, feet, north up)

enum DXFWriter {
    /// Plan coordinates: X east, Y north, in feet.
    private static func plan(_ p: SIMD3<Float>) -> (x: Double, y: Double) {
        (Double(p.x * feetPerMeter), Double(-p.z * feetPerMeter))
    }

    static func document(boxes: [ExportBox]) -> String {
        var out: [String] = []
        func pair(_ code: Int, _ value: String) {
            out.append(String(code))
            out.append(value)
        }
        func line(_ layer: String, _ a: (x: Double, y: Double), _ b: (x: Double, y: Double)) {
            pair(0, "LINE")
            pair(8, layer)
            pair(10, String(a.x)); pair(20, String(a.y)); pair(30, "0")
            pair(11, String(b.x)); pair(21, String(b.y)); pair(31, "0")
        }

        pair(0, "SECTION"); pair(2, "HEADER")
        pair(9, "$INSUNITS"); pair(70, "2")          // 2 = feet
        pair(0, "ENDSEC")
        pair(0, "SECTION"); pair(2, "ENTITIES")

        for box in boxes {
            let pts = box.footprint.map(plan)
            for i in 0..<4 {
                line(box.kind.dxfLayer, pts[i], pts[(i + 1) % 4])
            }
        }

        // Room names, placed at the average position of each room's elements.
        for (room, items) in Dictionary(grouping: boxes, by: { $0.room }).sorted(by: { $0.key < $1.key }) {
            let points = items.map { plan($0.center) }
            let x = points.map(\.x).reduce(0, +) / Double(points.count)
            let y = points.map(\.y).reduce(0, +) / Double(points.count)
            pair(0, "TEXT"); pair(8, "ROOM_NAMES")
            pair(10, String(x)); pair(20, String(y)); pair(30, "0")
            pair(40, "1.0"); pair(1, room)
        }

        pair(0, "ENDSEC"); pair(0, "EOF")
        return out.joined(separator: "\n") + "\n"
    }
}

// MARK: - STL (ASCII, feet, Y up)

enum STLWriter {
    static func document(name: String, boxes: [ExportBox]) -> String {
        var s = "solid \(name)\n"
        for box in boxes {
            for (a, b, c) in box.triangles {
                let pa = box.corners[a] * feetPerMeter
                let pb = box.corners[b] * feetPerMeter
                let pc = box.corners[c] * feetPerMeter
                let n = simd_normalize(simd_cross(pb - pa, pc - pa))
                s += "  facet normal \(formatNumber(n.x)) \(formatNumber(n.y)) \(formatNumber(n.z))\n"
                s += "    outer loop\n"
                for p in [pa, pb, pc] {
                    s += "      vertex \(formatNumber(p.x)) \(formatNumber(p.y)) \(formatNumber(p.z))\n"
                }
                s += "    endloop\n  endfacet\n"
            }
        }
        s += "endsolid \(name)\n"
        return s
    }
}

// MARK: - Collada (DAE, feet, Y up)

enum ColladaWriter {
    static func document(name: String, boxes: [ExportBox]) -> String {
        var geometries = ""
        var nodes = ""
        for (i, box) in boxes.enumerated() {
            let id = "geom\(i)"
            let positions = box.corners
                .map { p -> String in
                    let f = p * feetPerMeter
                    return "\(formatNumber(f.x)) \(formatNumber(f.y)) \(formatNumber(f.z))"
                }
                .joined(separator: " ")
            let indices = box.triangles
                .flatMap { [$0.0, $0.1, $0.2] }
                .map(String.init)
                .joined(separator: " ")
            geometries += """
            <geometry id="\(id)" name="\(xmlEscape(box.label))"><mesh>
            <source id="\(id)-pos"><float_array id="\(id)-pos-array" count="24">\(positions)</float_array>
            <technique_common><accessor source="#\(id)-pos-array" count="8" stride="3"><param name="X" type="float"/><param name="Y" type="float"/><param name="Z" type="float"/></accessor></technique_common></source>
            <vertices id="\(id)-vert"><input semantic="POSITION" source="#\(id)-pos"/></vertices>
            <triangles count="\(box.triangles.count)"><input semantic="VERTEX" source="#\(id)-vert" offset="0"/><p>\(indices)</p></triangles>
            </mesh></geometry>

            """
            nodes += "<node id=\"node\(i)\" name=\"\(xmlEscape(box.room + " " + box.label))\"><instance_geometry url=\"#\(id)\"/></node>\n"
        }

        return """
        <?xml version="1.0" encoding="utf-8"?>
        <COLLADA xmlns="http://www.collada.org/2005/11/COLLADASchema" version="1.4.1">
        <asset><contributor><authoring_tool>Floorwright</authoring_tool></contributor><unit name="foot" meter="0.3048"/><up_axis>Y_UP</up_axis></asset>
        <library_geometries>
        \(geometries)</library_geometries>
        <library_visual_scenes><visual_scene id="Scene" name="\(xmlEscape(name))">
        \(nodes)</visual_scene></library_visual_scenes>
        <scene><instance_visual_scene url="#Scene"/></scene>
        </COLLADA>

        """
    }

    private static func xmlEscape(_ s: String) -> String {
        s.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
