import json, datetime as dt
from zoneinfo import ZoneInfo
from adhanpy.PrayerTimes import PrayerTimes
from adhanpy.calculation.CalculationMethod import CalculationMethod as CM
from adhanpy.calculation.CalculationParameters import CalculationParameters
from adhanpy.calculation.Madhab import Madhab
from adhanpy.calculation.HighLatitudeRule import HighLatitudeRule

cities = [
 # name, lat, lng, method
 ("Mogadishu", 2.0469, 45.3182, "MUSLIM_WORLD_LEAGUE"),
 ("Hargeisa", 9.5600, 44.0650, "MUSLIM_WORLD_LEAGUE"),
 ("Djibouti", 11.5721, 43.1456, "MUSLIM_WORLD_LEAGUE"),
 ("Jigjiga", 9.3500, 42.8000, "MUSLIM_WORLD_LEAGUE"),
 ("Addis Ababa", 9.0300, 38.7400, "MUSLIM_WORLD_LEAGUE"),
 ("Nairobi", -1.2864, 36.8172, "MUSLIM_WORLD_LEAGUE"),
 ("Kampala", 0.3476, 32.5825, "MUSLIM_WORLD_LEAGUE"),
 ("Dar es Salaam", -6.7924, 39.2083, "MUSLIM_WORLD_LEAGUE"),
 ("Nairobi-Egyptian", -1.2864, 36.8172, "EGYPTIAN"),
 ("Mecca", 21.4225, 39.8262, "UMM_AL_QURA"),
 ("London", 51.5074, -0.1278, "MUSLIM_WORLD_LEAGUE"),
 ("Minneapolis", 44.9778, -93.2650, "NORTH_AMERICA"),
 ("Oslo", 59.9139, 10.7522, "MUSLIM_WORLD_LEAGUE"),
]
dates = ["2026-01-15","2026-03-08","2026-03-29","2026-06-21","2026-09-23","2026-10-25","2026-11-01","2026-12-21"]
out = []
for name, lat, lng, m in cities:
  for madhab in (["SHAFI","HANAFI"] if name in ("Mogadishu","Nairobi","London") else ["SHAFI"]):
    for ds in dates:
      d = dt.datetime.fromisoformat(ds)
      params = getattr(CM, m).value if False else None
      pt = PrayerTimes((lat, lng), d, calculation_method=getattr(CM, m), time_zone=ZoneInfo("UTC")) if madhab=="SHAFI" else None
      if madhab=="HANAFI":
        from adhanpy.calculation.CalculationMethod import CalculationMethod
        cp = CalculationParameters(method=getattr(CM, m)) if 'method' in CalculationParameters.__init__.__code__.co_varnames else None
        cp.madhab = Madhab.HANAFI
        pt = PrayerTimes((lat, lng), d, calculation_parameters=cp, time_zone=ZoneInfo("UTC"))
      def mins(t):
        return (t - dt.datetime(d.year,d.month,d.day,tzinfo=ZoneInfo("UTC"))).total_seconds()/60
      out.append({"city":name,"lat":lat,"lng":lng,"method":m,"madhab":madhab,"date":ds,
        "utcMinutes":[round(mins(x)) for x in (pt.fajr,pt.sunrise,pt.dhuhr,pt.asr,pt.maghrib,pt.isha)]})
json.dump(out, open("reference_times.json","w"), indent=0)
print(len(out)); print(out[0]); print([o for o in out if o['city']=='Oslo'][3])
