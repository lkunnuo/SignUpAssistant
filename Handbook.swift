import SwiftUI

struct ManualLink: View {
  let topic: GuideTopic
  let label: String
  let step: String?
  init(_ topic: GuideTopic, _ label: String, step: String? = nil) {
    self.topic = topic
    self.label = label
    self.step = step
  }
  var body: some View {
    Button(label) { GuidePanel.shared.open(topic, step: step) }.buttonStyle(.link)
  }
}

struct LessonHit: Identifiable {
  let topic: GuideTopic
  let index: Int
  var id: String { "\(topic.id)-\(index)" }
  var feature: Feature { topic.features[index] }
  static func results(_ text: String) -> [LessonHit] {
    let term = text.cleaned.replacingOccurrences(of: " ", with: "")
    let shortcuts: [String: (GuideTopic, String)] = [
      "苹果邮箱": (.apple, "apple.open"), "苹果邮件": (.apple, "apple.open"),
      "绑定邮箱": (.apple, "apple.open"),
      "绑定苹果邮箱": (.apple, "apple.open"), "收不到验证码": (.apple, "apple.nothing"),
      "收不到邮件": (.apple, "apple.nothing"), "授权失败": (.apple, "apple.denied"),
      "虚拟邮箱": (.virtual, "virtual.route"), "加号邮箱": (.virtual, "virtual.gmail"),
      "gmail+": (.virtual, "virtual.gmail"),
    ]
    let query =
      [
        "苹果邮箱": "apple邮件", "苹果邮件": "apple邮件", "绑定邮箱": "绑定apple邮件", "虚拟邮件": "虚拟邮箱", "收不到验证码": "验证码",
        "收不到邮件": "同步", "绑定苹果邮箱": "绑定apple邮件", "授权失败": "自动化", "加号邮箱": "加号", "gmail+": "gmail+",
      ][term] ?? term
    guard !query.isEmpty else { return [] }
    var matches = GuideTopic.allCases.flatMap { topic -> [LessonHit] in
      var result = [LessonHit]()
      for (index, feature) in topic.features.enumerated() {
        if (feature.title + " " + feature.body + " " + (feature.example?.check ?? "")).cleaned
          .replacingOccurrences(of: " ", with: "").contains(query)
        {
          result.append(LessonHit(topic: topic, index: index))
        }
      }
      if result.isEmpty
        && (topic.name + topic.heading + topic.summary).cleaned.replacingOccurrences(
          of: " ", with: ""
        ).contains(query)
      {
        result.append(LessonHit(topic: topic, index: 0))
      }
      return result
    }
    if let (topic, key) = shortcuts[term],
      let index = topic.features.firstIndex(where: { $0.id == key })
    {
      let hit = LessonHit(topic: topic, index: index)
      matches.removeAll(where: { $0.id == hit.id })
      matches.insert(hit, at: 0)
    }
    return matches
  }
}

struct FeatureGuide: View {
  @State private var topic: GuideTopic
  @State private var index: Int
  @State private var query = ""
  @State private var hits = [LessonHit]()
  @State private var compact = false
  @State private var practice: Bool
  func dismiss() { GuidePanel.shared.close() }
  @Environment(\.colorScheme) private var scheme
  init(topic: GuideTopic, step: String? = nil, practice: Bool = false) {
    _practice = State(initialValue: practice)
    _topic = State(initialValue: topic)
    _index = State(initialValue: topic.features.firstIndex { $0.id == step } ?? 0)
  }
  var lesson: Feature { topic.features[index] }
  var searching: Bool { !query.cleaned.isEmpty }
  var atEnd: Bool { index == topic.features.count - 1 }
  var accent: Color { scheme == .dark ? Color(red: 0.46, green: 0.75, blue: 1) : ocean }
  func show(_ item: GuideTopic, _ step: Int = 0) {
    topic = item
    index = step
  }
  func choose(_ hit: LessonHit) { show(hit.topic, hit.index) }
  func advance() {
    if !atEnd {
      index += 1
    } else if topic == .settings {
      dismiss()
    } else if let next = GuideTopic(rawValue: topic.id + 1) {
      query = ""
      show(next)
    }
  }
  var header: some View {
    HStack(spacing: 10) {
      BrandIcon(size: 34)
      Text("使用指南").font(.title2.bold())
      Spacer()
      if !compact && !practice {
        HStack {
          Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
          TextField("搜索步骤，例如「验证码」", text: $query).textFieldStyle(.plain)
            .onChange(of: query) { _, value in
              hits = LessonHit.results(value)
              if let first = hits.first { choose(first) }
            }
            .onSubmit {
              if let first = hits.first {
                choose(first)
                query = ""
              }
            }
          if !query.isEmpty {
            Button {
              query = ""
            } label: {
              Image(systemName: "xmark.circle.fill")
            }.buttonStyle(.plain).accessibilityLabel("清空搜索")
          }
        }.padding(.horizontal, 10).frame(width: 236, height: 31).background(
          .primary.opacity(0.06), in: .rect(cornerRadius: 10))
      }
      if !practice {
        Button {
          practice = true
        } label: {
          Label("模拟注册", systemImage: "graduationcap")
        }.help("用示例资料练习一次完整注册")
      }
      Button {
        compact.toggle()
        if compact { query = "" }
        GuidePanel.shared.compact(compact)
      } label: {
        Label(
          compact ? (practice ? "放大窗口" : "显示目录") : "边看边做",
          systemImage: compact ? "sidebar.left" : "rectangle.on.rectangle")
      }.help(compact ? "恢复完整指南" : "缩成置顶小窗，边看边操作。可拖动标题栏移动。")
      Button("关闭") { dismiss() }.keyboardShortcut(.cancelAction)
    }.padding(.horizontal, 18).padding(.vertical, 12)
  }
  @ViewBuilder var chapters: some View {
    if searching {
      Text("匹配步骤   \(hits.count)").font(.caption.bold()).foregroundStyle(.secondary).padding(8)
      ForEach(hits) { hit in
        let active = hit.topic == topic && hit.index == index
        Button {
          choose(hit)
        } label: {
          VStack(alignment: .leading, spacing: 4) {
            Text(hit.topic.name + " · 第 \(hit.index+1) 步").font(.caption).opacity(0.8)
            Text(hit.feature.title).font(.system(size: 13, weight: .medium)).fixedSize(
              horizontal: false, vertical: true)
          }.foregroundStyle(active ? Color.white : .primary)
            .frame(maxWidth: .infinity, alignment: .leading).padding(9).contentShape(Rectangle())
            .background(active ? ocean : .clear, in: .rect(cornerRadius: 9))
        }.buttonStyle(.plain).id(hit.id)
      }
    } else {
      ForEach(GuideTopic.allCases) { item in
        if item == .beginner || item == .sites {
          Text(item == .beginner ? "从这里开始" : "各项功能").font(.caption.weight(.medium)).foregroundStyle(
            .secondary
          )
          .padding(.horizontal, 10).padding(.top, 7).padding(.bottom, 3)
        }
        Button {
          show(item)
        } label: {
          HStack(spacing: 8) {
            Image(systemName: item.symbol).frame(width: 19)
            Text(item.name).font(.system(size: 13, weight: item == topic ? .semibold : .regular))
            Spacer(minLength: 0)
            Text("\(item.features.count)").font(.caption).monospacedDigit().opacity(0.68)
          }.foregroundStyle(item == topic ? Color.white : .primary)
            .padding(.horizontal, 9).frame(height: 29).contentShape(Rectangle())
            .background(item == topic ? ocean : .clear, in: .rect(cornerRadius: 9))
        }.buttonStyle(.plain).id(item.id).accessibilityAddTraits(item == topic ? .isSelected : [])
      }
    }
  }
  var sidebar: some View {
    ScrollViewReader { reader in
      ScrollView {
        VStack(alignment: .leading, spacing: 3) { chapters }.padding(10)
      }.onChange(of: topic, initial: true) { _, value in if !searching { reader.scrollTo(value.id) }
      }
      .onChange(of: query) { _, _ in
        if searching {
          if let first = hits.first { reader.scrollTo(first.id, anchor: .top) }
        } else {
          reader.scrollTo(topic.id)
        }
      }
    }.frame(width: 194)
  }
  var lessonHeader: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(topic.heading).font(.system(size: 19, weight: .bold)).lineLimit(1).minimumScaleFactor(
          0.86)
        Spacer()
        Menu {
          ForEach(Array(topic.features.enumerated()), id: \.element.id) { i, step in
            Button("\(i+1)   " + step.title) { index = i }
          }
        } label: {
          Label("步骤目录", systemImage: "list.number")
        }
        .fixedSize()
      }
      HStack(spacing: 4) {
        ForEach(topic.features.indices, id: \.self) { i in
          Button {
            index = i
          } label: {
            Capsule().fill(i <= index ? ocean : Color.secondary.opacity(0.18)).frame(height: 4)
              .frame(height: 14).contentShape(Rectangle())
          }.buttonStyle(.plain).help(topic.features[i].title)
            .accessibilityLabel("第 \(i+1) 步，" + topic.features[i].title)
        }
      }
    }.padding(.horizontal, 24).padding(.top, 18).padding(.bottom, 8)
  }
  var reading: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 14) {
        if index == 0 {
          Text(topic.summary).foregroundStyle(.secondary).font(.system(size: 13))
            .lineSpacing(3).fixedSize(horizontal: false, vertical: true)
        }
        HStack(spacing: 10) {
          Text("\(index+1) / \(topic.features.count)").font(.system(size: 12, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(accent).padding(.horizontal, 9).padding(.vertical, 5).background(
              accent.opacity(0.105), in: .capsule)
          Text(lesson.title).font(.system(size: 17, weight: .bold))
        }
        if let example = lesson.example {
          ExampleView(example: example)
          Text(lesson.body).font(.system(size: 14)).lineSpacing(5).fixedSize(
            horizontal: false, vertical: true
          ).textSelection(.enabled)
          HStack(alignment: .top, spacing: 8) {
            Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            Text(example.check).font(.system(size: 13, weight: .medium)).lineSpacing(3).fixedSize(
              horizontal: false, vertical: true)
          }
        }
      }.padding(.horizontal, compact ? 16 : 24).padding(.vertical, 6).frame(
        maxWidth: .infinity, alignment: .leading)
    }.id(lesson.id)
  }
  var footer: some View {
    HStack(spacing: 10) {
      if topic == .beginner && index == 0 {
        Button("如何绑定邮件？") {
          query = ""
          show(.apple)
        }.buttonStyle(.link)
      } else if topic == .virtual && index == 6 {
        Button("查看收信测试") {
          query = ""
          show(.check)
        }.buttonStyle(.link)
      } else {
        Button("返回第一步") { index = 0 }.buttonStyle(.link).disabled(index == 0)
      }
      Spacer()
      Button("上一步") { if index > 0 { index -= 1 } }.disabled(index == 0)
      Button(
        !atEnd
          ? "下一步"
          : topic == .settings ? "完成" : "下一章 · " + (GuideTopic(rawValue: topic.id + 1)?.name ?? ""),
        action: advance
      )
      .buttonStyle(.borderedProminent)
    }.controlSize(.large).padding(.horizontal, 22).padding(.vertical, 13)
  }
  var body: some View {
    VStack(spacing: 0) {
      header
      Divider()
      if practice {
        PracticeView { practice = false }
      } else {
        HStack(spacing: 0) {
          if !compact {
            sidebar
            Divider()
          }
          if searching && hits.isEmpty {
            VStack(spacing: 12) {
              Text("没有找到相关教程").font(.headline)
              Button("查看全部章节") { query = "" }
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
          } else {
            VStack(spacing: 0) {
              lessonHeader
              reading
              Divider()
              footer
            }.frame(maxWidth: .infinity, maxHeight: .infinity)
              .background(.background.opacity(0.68))
          }
        }
      }
    }.frame(width: compact ? 514 : 776, height: compact ? 552 : 592).background(Backdrop()).tint(
      ocean)
  }
}
