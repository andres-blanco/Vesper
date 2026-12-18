import MapKit
import SwiftUI

extension MapPlace {
  var coordinate: CLLocationCoordinate2D { .init(latitude: latitude, longitude: longitude) }

  static var world: MapCameraPosition {
    .region(
      MKCoordinateRegion(
        center: .init(latitude: 20, longitude: 10),
        span: .init(latitudeDelta: 135, longitudeDelta: 340)))
  }

  var camera: MapCameraPosition {
    let distance: Double = scale == .site ? 2200 : scale == .locality ? 65000 : 2_400_000
    return .region(
      MKCoordinateRegion(
        center: coordinate, latitudinalMeters: distance, longitudinalMeters: distance))
  }
}

// Group close markers at the current zoom, keeping the selected place on top.
struct MapPin: Identifiable {
  let id: MapPlace
  var count: Int
  var places: Int

  static func pins(_ stops: [MapStop], selected: MapPlace?, spacing: Double) -> [MapPin] {
    var pins = [MapPin]()
    let ordered = stops.filter { $0.place == selected } + stops.filter { $0.place != selected }
    for stop in ordered {
      let point = MKMapPoint(stop.place.coordinate)
      if let i = pins.firstIndex(where: {
        let other = MKMapPoint($0.id.coordinate)
        return hypot(point.x - other.x, point.y - other.y) < spacing
      }) {
        pins[i].count += stop.works.count
        pins[i].places += 1
      } else {
        pins.append(MapPin(id: stop.place, count: stop.works.count, places: 1))
      }
    }
    return pins
  }
}

struct WorldMap: View {
  @EnvironmentObject var lib: Library
  @EnvironmentObject var tv: TVSession
  let stops: [MapStop]?
  let focus: Work?
  @State private var camera: MapCameraPosition = MapPlace.world
  @State private var visible = MKMapRect.world
  @State private var selection: MapPlace?
  @State private var overview = true

  private func select(_ place: MapPlace?) {
    overview = place == nil
    selection = place
    withAnimation { camera = place?.camera ?? MapPlace.world }
  }

  private func activate(_ pin: MapPin) {
    if pin.places == 1 || visible.width < 500 {
      select(pin.id)
    } else {
      overview = false
      selection = nil
      let point = MKMapPoint(pin.id.coordinate)
      let width = visible.width / 3
      let height = visible.height / 3
      withAnimation {
        camera = .rect(
          MKMapRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height))
      }
    }
  }

  private func marker(_ pin: MapPin) -> some View {
    let selected = selection == pin.id
    let hint = pin.places > 1 ? "Zoom in on \(pin.places) places" : pin.id.name
    return Button {
      activate(pin)
    } label: {
      Group {
        if pin.places > 1 {
          HStack(spacing: 3) {
            Image(systemName: "plus").font(.system(size: 9, weight: .bold))
            Text(pin.count.formatted()).font(.system(size: 12, weight: .bold, design: .rounded))
          }.padding(.horizontal, 7)
        } else if pin.count > 1 {
          Text(pin.count.formatted()).font(.system(size: 12, weight: .bold, design: .rounded))
        } else {
          Image(systemName: pin.id.scale == .site ? "building.columns.fill" : "paintpalette.fill")
            .font(.system(size: 14))
        }
      }.frame(minWidth: 30, minHeight: 30).padding(
        .horizontal, pin.places == 1 && pin.count >= 1000 ? 5 : 0
      )
      .foregroundStyle(ink).background(selected ? Color.white : gold, in: Capsule())
      .overlay(Capsule().strokeBorder(ink, lineWidth: 1.5))
      .shadow(color: .black.opacity(0.45), radius: 3, y: 2)
    }.buttonStyle(.plain).help(hint).accessibilityLabel(hint)
  }

  private func map(_ nearby: [MapStop]) -> some View {
    GeometryReader { geometry in
      let size = geometry.size
      let spacing = visible.width / max(1, size.width) * 51
      let pins = MapPin.pins(nearby, selected: selection, spacing: spacing)
      MapReader { proxy in
        Map(position: $camera, interactionModes: [.pan, .zoom]) {}
          .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
          .mapControls { MapZoomStepper() }
          .onMapCameraChange(frequency: .continuous) { context in
            visible = context.rect
            if camera.positionedByUser {
              overview = false
              if let selection, !context.rect.contains(MKMapPoint(selection.coordinate)) {
                self.selection = nil
              }
            }
          }
          .overlay {
            ForEach(pins) { pin in
              if let point = proxy.convert(pin.id.coordinate, to: .local) {
                marker(pin).position(point)
              }
            }
          }.clipped()
          .onChange(of: size) { _, size in
            // Window resizing can change the viewport without a camera event.
            if let center = proxy.convert(
              CGPoint(x: size.width / 2, y: size.height / 2), from: .local),
              let top = proxy.convert(CGPoint(x: size.width / 2, y: 0), from: .local),
              size.height > 0
            {
              let mid = MKMapPoint(center)
              let dy = mid.y - MKMapPoint(top).y
              let dx = dy * size.width / size.height
              if dy > 0 {
                visible = MKMapRect(x: mid.x - dx, y: mid.y - dy, width: dx * 2, height: dy * 2)
              }
            }
          }
      }
      .overlay(alignment: .topLeading) {
        Button {
          select(nil)
        } label: {
          Label("Show world", systemImage: "globe").padding(.horizontal, 14).padding(.vertical, 9)
            .background(surface, in: Capsule())
        }.buttonStyle(.plain).padding(16)
      }
    }
  }

  private func row(_ work: Work, title: String, subtitle: String, action: @escaping () -> Void)
    -> some View
  {
    Button(action: action) {
      HStack(spacing: 13) {
        Artwork(w: work, size: 180).frame(width: 70, height: 62)
          .clipShape(RoundedRectangle(cornerRadius: 6))
        VStack(alignment: .leading, spacing: 5) {
          Text(title).font(.system(size: 14, weight: .medium)).lineLimit(2)
          Text(subtitle).foregroundStyle(soft).font(.callout).lineLimit(2)
        }
        Spacer(minLength: 0)
        Image(systemName: "chevron.right").foregroundStyle(gold).font(.caption)
      }.contentShape(Rectangle())
    }.buttonStyle(.plain)
  }

  @ViewBuilder private func sidebar(_ nearby: [MapStop]) -> some View {
    let selected = nearby.first { $0.place == selection }
    VStack(alignment: .leading, spacing: 14) {
      HStack {
        if selected != nil {
          Button {
            selection = nil
          } label: {
            Label("Places in view", systemImage: "chevron.left")
          }
          .buttonStyle(.plain).foregroundStyle(gold)
        } else {
          Button {
            lib.browse(.all)
          } label: {
            Label("Gallery", systemImage: "square.grid.2x2")
          }
          .buttonStyle(.plain).foregroundStyle(gold)
        }
        Spacer()
        CatalogMenu()
      }
      if let selected {
        Text(selected.place.name).font(serif(25)).lineLimit(2)
        let kind =
          selected.place.scale == .site
          ? "Site" : selected.place.scale == .region ? "Region of origin" : "Place of origin"
        Text("\(kind) · " + count(selected.works.count)).foregroundStyle(soft)
      } else {
        Text("World map").font(serif(30))
        Text(
          "Buildings by location, paintings by origin. Regional markers are approximate. Select a group with + to zoom in."
        )
        .foregroundStyle(soft).lineSpacing(3)
        let places = nearby.count == 1 ? "1 place" : "\(nearby.count) places"
        Kicker(
          places + (overview ? " · " : " in view · ")
            + count(nearby.reduce(0) { $0 + $1.works.count }))
      }
      Divider()
      if stops == nil {
        ProgressView().controlSize(.small)
      } else if nearby.isEmpty {
        Text(
          stops?.isEmpty == true
            ? "No mapped works match your search." : "No mapped works in this area."
        )
        .foregroundStyle(soft)
        if !lib.query.isEmpty { Button("Clear search") { lib.query = "" } }
      }
      ScrollView {
        LazyVStack(alignment: .leading, spacing: 14) {
          if let selected {
            ForEach(selected.works) { work in
              row(
                work, title: work.title,
                subtitle: [work.artist, work.year].filter { !$0.isEmpty }.joined(separator: " · ")
              ) {
                if tv.selecting { tv.toggle(work) } else { lib.openTile(work, selected.works) }
              }
            }
          } else {
            ForEach(nearby) { stop in
              let work = stop.works[0]
              let subtitle = stop.place.scale == .site ? work.museum : count(stop.works.count)
              row(work, title: stop.place.name, subtitle: subtitle) { select(stop.place) }
            }
          }
        }
      }.id(selected?.id).scrollIndicators(.never)
    }.padding(22).frame(width: 340).background(surface)
  }

  private func count(_ n: Int) -> String { n == 1 ? "1 work" : "\(n.formatted()) works" }

  var body: some View {
    let nearby = (stops ?? []).filter { visible.contains(MKMapPoint($0.place.coordinate)) }
    HStack(spacing: 0) {
      map(nearby)
      sidebar(overview ? stops ?? [] : nearby)
    }
    .onChange(of: focus, initial: true) { _, work in
      if let place = work?.mapPlace { select(place) }
    }
    .onChange(of: lib.query) { _, _ in select(nil) }
    .onChange(of: lib.discipline) { _, _ in select(nil) }
  }
}
