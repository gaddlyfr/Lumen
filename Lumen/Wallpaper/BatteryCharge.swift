import IOKit.ps

enum BatteryCharge {
    static var percent: Int? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() else { return nil }
        for index in 0..<CFArrayGetCount(sources) {
            guard let pointer = CFArrayGetValueAtIndex(sources, index) else { continue }
            let source = Unmanaged<CFTypeRef>.fromOpaque(pointer).takeUnretainedValue()
            guard let values = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
                  values[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                  let current = values[kIOPSCurrentCapacityKey] as? Int,
                  let maximum = values[kIOPSMaxCapacityKey] as? Int, maximum > 0 else { continue }
            return Int((100 * Double(current) / Double(maximum)).rounded())
        }
        return nil
    }
}
