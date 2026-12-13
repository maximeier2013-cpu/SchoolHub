import SwiftUI
import WidgetKit
import UserNotifications

@main struct SchoolHubApp: App { var body: some Scene { WindowGroup { Home() } } }
@MainActor final class Hub: ObservableObject {
    @Published var data = SharedStore.load()
    @Published var login = Vault.load() ?? Login(server:"",school:"",user:"",password:"")
    @Published var busy = false
    @Published var message = ""
    @Published var selected = Date()
    @Published var notifications = UserDefaults.standard.bool(forKey:"notifications")
    func save() { SharedStore.save(data); WidgetCenter.shared.reloadAllTimelines() }
    func sync() async {
        guard !busy else { return }; busy = true; defer { busy = false }
        do {
            let api = try Untis(login); let cal = Calendar.current
            let start = cal.date(byAdding:.day,value:-7,to:Date()) ?? Date(); let end = cal.date(byAdding:.day,value:21,to:Date()) ?? Date()
            let fresh = try await api.fetch(from:start,to:end)
            try Vault.save(login)
            let previous = data.lessons
            data.lessons = fresh; data.synced = Date(); save(); message = "Stundenplan aktualisiert."
            if notifications && !previous.isEmpty {
                let old = Set(previous.filter(\.cancelled).map(\.id))
                let changed = fresh.filter { $0.cancelled && !old.contains($0.id) && ($0.start ?? .distantPast) > Date() }
                for l in changed { let c = UNMutableNotificationContent(); c.title = "Unterricht entfällt"; c.body = "\(l.subject) · \(l.time)"; c.sound = .default; try? await UNUserNotificationCenter.current().add(UNNotificationRequest(identifier:"cancel-\(l.id)",content:c,trigger:nil)) }
            }
        } catch { message = error.localizedDescription }
    }
    func enableNotifications() async { notifications = (try? await UNUserNotificationCenter.current().requestAuthorization(options:[.alert,.sound,.badge])) ?? false; UserDefaults.standard.set(notifications,forKey:"notifications") }
    func average(_ grades:[Grade]) -> Double? { let w = grades.reduce(0){$0+$1.weight}; return w > 0 ? grades.reduce(0){$0+$1.value*$1.weight}/w : nil }
    var subjects: [String] { Array(Set(data.grades.map(\.subject))).sorted() }
    var overall: Double? { let a = subjects.compactMap { s in average(data.grades.filter{$0.subject == s}) }; return a.isEmpty ? nil : a.reduce(0,+)/Double(a.count) }
}
struct Home: View {
    @StateObject private var hub = Hub()
    @Environment(\.scenePhase) private var phase
    var body: some View {
        TabView {
            NavigationStack { Dashboard(hub:hub) }.tabItem { Label("Heute",systemImage:"house.fill") }
            NavigationStack { Timetable(hub:hub) }.tabItem { Label("Plan",systemImage:"calendar") }
            NavigationStack { Grades(hub:hub) }.tabItem { Label("Noten",systemImage:"graduationcap") }
            NavigationStack { Tasks(hub:hub) }.tabItem { Label("Aufgaben",systemImage:"checklist") }
            NavigationStack { Settings(hub:hub) }.tabItem { Label("Mehr",systemImage:"gearshape") }
        }.tint(.blue).onChange(of:phase) { _, value in if value == .active && !hub.login.password.isEmpty && Date().timeIntervalSince(hub.data.synced ?? .distantPast) > 300 { Task { await hub.sync() } } }
    }
}
struct LessonRow: View {
    let lesson: Lesson
    var body: some View { HStack(spacing:14) { RoundedRectangle(cornerRadius:4).fill(lesson.cancelled ? Color.red : Color.blue).frame(width:5); VStack(alignment:.leading,spacing:4) { Text(lesson.subject).font(.headline).strikethrough(lesson.cancelled); Text(lesson.time).font(.subheadline).foregroundStyle(.secondary); if !lesson.teacher.isEmpty { Text(lesson.teacher).font(.caption).foregroundStyle(.secondary) } }; Spacer(); Text(lesson.cancelled ? "Entfällt" : lesson.code == "irregular" ? "Geändert" : lesson.room).font(.caption.bold()).foregroundStyle(lesson.cancelled ? Color.red : Color.secondary) }.padding(.vertical,6) }
}
struct Dashboard: View {
    @ObservedObject var hub: Hub
    var today: [Lesson] { hub.data.lessons.filter{$0.date == dayNumber(Date())} }
    var next: Lesson? { hub.data.lessons.first{ !$0.cancelled && ($0.start ?? .distantPast) > Date() } }
    var body: some View { ScrollView { VStack(alignment:.leading,spacing:18) {
        Text(Date(),format:.dateTime.weekday(.wide).day().month(.wide)).foregroundStyle(.secondary)
        VStack(alignment:.leading,spacing:10) { Label("Nächste Stunde",systemImage:"clock").font(.subheadline); Text(next?.subject ?? "Keine Stunde geladen").font(.title.bold()); Text(next.map { $0.time + " · " + $0.room } ?? "WebUntis unter Mehr verbinden").font(.subheadline); if let d = next?.start { Text(d,format:.dateTime.weekday(.wide).day().month()).font(.caption) } }.frame(maxWidth:.infinity,alignment:.leading).padding(22).foregroundStyle(.white).background(LinearGradient(colors:[.blue,.indigo],startPoint:.topLeading,endPoint:.bottomTrailing),in:RoundedRectangle(cornerRadius:24))
        HStack { metric("Notenschnitt",hub.overall.map{String(format:"%.2f",$0)} ?? "–",.green); metric("Ausfälle heute",String(today.filter(\.cancelled).count),.orange) }
        Text("Heute").font(.title2.bold()); if today.isEmpty { Text("Keine Stunden gespeichert.").foregroundStyle(.secondary) }; ForEach(today) { LessonRow(lesson:$0); Divider() }
        if let date = hub.data.synced { Text("Synchronisiert: \(date.formatted())").font(.caption).foregroundStyle(.secondary) }
        if !hub.message.isEmpty { Text(hub.message).font(.caption) }
    }.padding() }.navigationTitle("SchoolHub").refreshable { await hub.sync() } }
    func metric(_ title:String,_ value:String,_ color:Color) -> some View { VStack(alignment:.leading,spacing:8) { Text(title).font(.caption).foregroundStyle(.secondary); Text(value).font(.largeTitle.bold()).foregroundStyle(color) }.frame(maxWidth:.infinity,alignment:.leading).padding().background(.thinMaterial,in:RoundedRectangle(cornerRadius:20)) }
}
struct Timetable: View {
    @ObservedObject var hub: Hub
    var body: some View { List {
        Section { DatePicker("Datum",selection:$hub.selected,displayedComponents:.date); HStack { Button { hub.selected = Calendar.current.date(byAdding:.day,value:-1,to:hub.selected) ?? hub.selected } label:{ Image(systemName:"chevron.left") }; Spacer(); Button("Heute") { hub.selected = Date() }; Spacer(); Button { hub.selected = Calendar.current.date(byAdding:.day,value:1,to:hub.selected) ?? hub.selected } label:{Image(systemName:"chevron.right")} }.buttonStyle(.borderless) }
        Section("Unterricht") { let rows = hub.data.lessons.filter{$0.date == dayNumber(hub.selected)}; if rows.isEmpty { Text("Keine gespeicherten Stunden") }; ForEach(rows) { LessonRow(lesson:$0) } }
        Section("Woche") { let start = Calendar.current.dateInterval(of:.weekOfYear,for:hub.selected)?.start ?? hub.selected; ForEach(0..<7) { i in let d = Calendar.current.date(byAdding:.day,value:i,to:start) ?? start; let rows = hub.data.lessons.filter{$0.date == dayNumber(d)}; Button { hub.selected = d } label:{ VStack(alignment:.leading) { Text(d,format:.dateTime.weekday(.wide).day().month()); Text(rows.map{($0.cancelled ? "× " : "")+$0.subject}.joined(separator:" · ")).font(.caption).foregroundStyle(.secondary) } } } }
    }.navigationTitle("Stundenplan").refreshable { await hub.sync() } }
}
struct Grades: View {
    @ObservedObject var hub: Hub
    @State private var subject = ""; @State private var grade = 2.0; @State private var weight = 1.0; @State private var kind = "Schriftlich"; @State private var editing: UUID?; @State private var show = false
    var body: some View { List {
        Section("Gesamtdurchschnitt (Fächer gleich gewichtet)") { Text(hub.overall.map{String(format:"%.2f",$0)} ?? "–").font(.largeTitle.bold()).foregroundStyle(.blue) }
        ForEach(hub.subjects,id:\.self) { s in Section { ForEach(hub.data.grades.filter{$0.subject == s}) { g in Button { editing = g.id; subject = g.subject; grade = g.value; weight = g.weight; kind = g.kind; show = true } label:{ HStack { VStack(alignment:.leading) { Text(g.kind); Text("Gewicht \(g.weight.formatted())").font(.caption).foregroundStyle(.secondary) }; Spacer(); Text(g.value.formatted()).font(.headline) } }.swipeActions { Button(role:.destructive) { hub.data.grades.removeAll{$0.id == g.id}; hub.save() } label:{Label("Löschen",systemImage:"trash")} } } } header:{ Text("\(s) · Ø \(hub.average(hub.data.grades.filter{$0.subject == s}).map{String(format:"%.2f",$0)} ?? "–")") } }
    }.navigationTitle("Noten").toolbar { Button { editing = nil; subject = ""; grade = 2; weight = 1; kind = "Schriftlich"; show = true } label:{Image(systemName:"plus")} }.sheet(isPresented:$show) { NavigationStack { Form { TextField("Fach",text:$subject); Stepper("Note: \(grade.formatted())",value:$grade,in:1...6,step:0.25); Stepper("Gewicht: \(weight.formatted())",value:$weight,in:0.25...10,step:0.25); Picker("Art",selection:$kind) { ForEach(["Schriftlich","Mündlich","Sonstiges"],id:\.self){Text($0)} } }.navigationTitle(editing == nil ? "Neue Note" : "Note bearbeiten").toolbar { ToolbarItem(placement:.cancellationAction){Button("Abbrechen"){show = false}}; ToolbarItem(placement:.confirmationAction){Button("Speichern") { let g = Grade(id:editing ?? UUID(),subject:subject.trimmingCharacters(in:.whitespacesAndNewlines),value:grade,weight:weight,kind:kind); hub.data.grades.removeAll{$0.id == g.id}; hub.data.grades.append(g); hub.save(); show = false }.disabled(subject.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)} } } } }
}
struct Tasks: View {
    @ObservedObject var hub: Hub
    @State private var title = ""; @State private var subject = ""; @State private var due = Date(); @State private var exam = false; @State private var show = false
    var body: some View { List { ForEach([true,false],id:\.self) { isExam in Section(isExam ? "Klassenarbeiten" : "Hausaufgaben") { ForEach(hub.data.tasks.filter{$0.exam == isExam}.sorted{$0.due < $1.due}) { item in HStack { Button { if let i = hub.data.tasks.firstIndex(where:{$0.id == item.id}) { hub.data.tasks[i].done.toggle(); hub.save() } } label:{Image(systemName:item.done ? "checkmark.circle.fill" : "circle")}.buttonStyle(.borderless); VStack(alignment:.leading) { Text(item.title).strikethrough(item.done); Text(item.subject + " · " + item.due.formatted(date:.abbreviated,time:.omitted)).font(.caption).foregroundStyle(.secondary) } }.swipeActions { Button(role:.destructive) { hub.data.tasks.removeAll{$0.id == item.id}; hub.save() } label:{Label("Löschen",systemImage:"trash")} } } } } }.navigationTitle("Aufgaben").toolbar { Button { show = true } label:{Image(systemName:"plus")} }.sheet(isPresented:$show) { NavigationStack { Form { TextField("Titel",text:$title); TextField("Fach",text:$subject); DatePicker("Termin",selection:$due,displayedComponents:.date); Toggle("Klassenarbeit",isOn:$exam) }.navigationTitle("Neuer Termin").toolbar { ToolbarItem(placement:.cancellationAction){Button("Abbrechen"){show = false}}; ToolbarItem(placement:.confirmationAction){Button("Speichern"){hub.data.tasks.append(TaskItem(title:title,subject:subject,due:due,exam:exam)); hub.save(); title = ""; subject = ""; show = false}.disabled(title.isEmpty)} } } } }
}
struct Settings: View {
    @ObservedObject var hub: Hub
    var body: some View { Form { Section("WebUntis") { TextField("Server: …webuntis.com",text:$hub.login.server).textInputAutocapitalization(.never).autocorrectionDisabled(); TextField("Schulkennung",text:$hub.login.school).autocorrectionDisabled(); TextField("Benutzername",text:$hub.login.user).textInputAutocapitalization(.never).autocorrectionDisabled(); SecureField("Passwort",text:$hub.login.password); Button { Task { await hub.sync() } } label:{ if hub.busy { ProgressView() } else { Text("Verbinden / synchronisieren") } }.disabled(hub.busy || hub.login.server.isEmpty || hub.login.school.isEmpty || hub.login.user.isEmpty || hub.login.password.isEmpty); if !hub.message.isEmpty { Text(hub.message).font(.footnote) }; Button("WebUntis trennen",role:.destructive) { Vault.clear(); hub.login = Login(server:"",school:"",user:"",password:""); hub.data.lessons = []; hub.data.synced = nil; hub.save() }.disabled(hub.busy) }
        Section("Mitteilungen") { Button(hub.notifications ? "Mitteilungen aktiviert" : "Mitteilungen erlauben") { Task { await hub.enableNotifications() } }; Text("Ausfälle werden bei einer Synchronisierung erkannt. Keine Server-Push-Mitteilungen.").font(.caption) }
        Section("Datenschutz") { Text("Noten und Aufgaben bleiben lokal. Zugangsdaten werden in der Keychain gespeichert."); Text("SchoolHub ist keine offizielle Untis-App.").foregroundStyle(.secondary) }
    }.navigationTitle("Einstellungen") }
}
