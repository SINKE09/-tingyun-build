import UniformTypeIdentifiers

extension UTType {
    /// 停云归档：本质是 zip（stored），扩展名 .tingyun。
    /// 标识符以 Bundle ID（com.tingyun.app）为前缀，确保系统能稳定注册这种文稿类型。
    static let tingyunArchive = UTType(exportedAs: "com.tingyun.app.archive", conformingTo: .zip)
}
