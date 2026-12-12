import Planner

extension RecapCenter {
    static func makeForApp() -> RecapCenter {
        let center = RecapCenter(capabilities: .current)
        #if os(iOS)
        center.performBackgroundWork = { work in
            let backgroundTask = BackgroundTask(name: "Recap.Arrival")
            await work()
            backgroundTask.end()
        }
        #endif
        center.start()
        return center
    }
}
