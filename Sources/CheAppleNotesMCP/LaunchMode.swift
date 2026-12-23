/// What the program was started for, from the words of the command line.
enum LaunchMode: Equatable {
    case version, help, setup, cli, server

    /// - Parameter words: the command line without the path of the program.
    init(_ words: [String]) {
        let own = Self.wordsOfTheProgram(words)
        if own.contains("--version") || own.contains("-v") {
            self = .version
        } else if own.contains("--help") || own.contains("-h") {
            self = .help
        } else if own.contains("--setup") {
            self = .setup
        } else {
            self = own.contains("--cli") ? .cli : .server
        }
    }

    /// The words without the values of the options after `--cli <tool>`. Those
    /// belong to the tool, also when one of them is `-v` or `--help`.
    private static func wordsOfTheProgram(_ words: [String]) -> [String] {
        guard let cli = words.firstIndex(of: "--cli"),
              cli + 1 < words.count, !words[cli + 1].hasPrefix("--")
        else { return words }
        var own = Array(words[...cli])
        var index = cli + 1
        while index < words.count {
            let word = words[index]
            own.append(word)
            // The five options of the program take no value.
            let takesValue = word.hasPrefix("--") && !["--version", "--help", "--setup"].contains(word)
            index += takesValue ? 2 : 1
        }
        return own
    }
}
