// Extra layers: shops and services (6.0). Each is a set of pins that stays off the map until it's asked for, so 1,100 shops
// don't bury the places. `from` names the GTAVIMap groups (import-spots.mjs reads it); the rest is what the apps show.
// `also` is what else people type for it. `tick` is only for things you finish; a gas station has none.
export const GROUPS = [
  { id: "car", name: "Car" }, { id: "money", name: "Money" }, { id: "gear", name: "Weapons & style" }, { id: "food", name: "Food & drink" }, { id: "around", name: "Getting around" },
]
const CAR = "#0a84ff", MONEY = "#248a4b", GEAR = "#e0434f", FOOD = "#d9730d", AROUND = "#0f9aa6"
export const LAYERS = [
  { id: "gas", group: "car", name: "Gas stations", one: "Gas station", color: CAR, symbol: "fuelpump.fill", also: "petrol fuel", note: "Fill up here.", from: ["gas_stations"] },
  { id: "spray", group: "car", name: "Pay 'n' Spray", one: "Pay 'n' Spray", color: CAR, symbol: "paintbrush.fill", also: "respray paint repair police", note: "Fixes and repaints your car, which shakes off the police if nobody sees you go in.", from: ["native_pay_n_spray"] },
  { id: "mod", group: "car", name: "Mod shops", one: "Mod shop", color: CAR, symbol: "wrench.and.screwdriver.fill", also: "customs garage upgrade tuning", note: "Paint, parts and repairs for cars and bikes.", from: ["native_mod_shops"] },
  { id: "garage", group: "car", name: "Garages", one: "Garage", color: CAR, symbol: "door.garage.closed", also: "parking storage", note: "Places to keep your cars. Some have to be bought first.", from: ["garages", "purchasable_garages"] },
  { id: "wash", group: "car", name: "Car washes", one: "Car wash", color: CAR, symbol: "drop.fill", also: "clean", note: "Gets the dirt and blood off.", from: ["native_region_car_washes"] },
  { id: "charge", group: "car", name: "Car chargers", one: "Car charger", color: CAR, symbol: "bolt.fill", also: "electric ev charging", note: "For electric cars.", from: ["native_region_electric_chargers"] },
  { id: "atm", group: "money", name: "ATMs", one: "ATM", color: MONEY, symbol: "banknote.fill", also: "cash machine deposit", note: "Pay your cash in here so you don't carry it around.", from: ["native_world_atms"] },
  { id: "bank", group: "money", name: "Banks", one: "Bank", color: MONEY, symbol: "building.columns.fill", also: "fleeca lombank", note: "Branches across the state.", from: ["native_region_banks", "big_banks"] },
  { id: "loan", group: "money", name: "Payday loans", one: "Payday loans", color: MONEY, symbol: "dollarsign.circle.fill", also: "cash advance", note: "Quick cash shops.", from: ["native_region_payday_loans"] },
  { id: "guns", group: "gear", name: "Gun stores", one: "Gun store", color: GEAR, symbol: "scope", also: "ammunation ammu nation weapons ammo armour armor", note: "Weapons, ammo and body armour.", from: ["native_gun_stores"] },
  { id: "range", group: "gear", name: "Shooting ranges", one: "Shooting range", color: GEAR, symbol: "target", also: "practice", note: "Practise your aim.", from: ["native_region_shooting_ranges"] },
  { id: "clothes", group: "gear", name: "Clothes shops", one: "Clothes shop", color: GEAR, symbol: "tshirt.fill", also: "clothing outfit shoes suit thrift swimwear", note: "A change of clothes helps when the police know what you look like.", from: ["native_classified_sportswear", "native_classified_casual_street", "native_classified_footwear", "native_classified_souvenir_swimwear", "native_region_souvenir_swimwear", "native_region_thrift", "native_region_formal"] },
  { id: "hair", group: "gear", name: "Hair & beauty", one: "Salon", color: GEAR, symbol: "scissors", also: "barber haircut salon beard nails", note: "Haircuts, beards and make-up.", from: ["native_hair_beauty"] },
  { id: "tattoo", group: "gear", name: "Tattoo parlours", one: "Tattoo parlour", color: GEAR, symbol: "pencil.tip", also: "ink parlor", note: "New ink.", from: ["native_tattoos"] },
  { id: "gym", group: "gear", name: "Gyms", one: "Gym", color: GEAR, symbol: "dumbbell.fill", also: "workout fitness muscle", note: "Places to work out.", from: ["native_region_gyms"] },
  { id: "tech", group: "gear", name: "Electronics", one: "Electronics shop", color: GEAR, symbol: "headphones", also: "phone games", note: "Phones, games and gadgets.", from: ["native_region_electronics"] },
  { id: "grocer", group: "food", name: "Convenience stores", one: "Convenience store", color: FOOD, symbol: "cart.fill", also: "247 24/7 grocery liquor snacks shop supermarket", note: "Snacks and drinks.", from: ["native_region_convenience_stores", "native_region_liquor_stores"] },
  { id: "burger", group: "food", name: "Fast food", one: "Fast food", color: FOOD, symbol: "takeoutbag.and.cup.and.straw.fill", also: "burger taco pizza drive thru eat", note: "Burgers, tacos and chicken.", from: ["native_region_fast_food"] },
  { id: "cafe", group: "food", name: "Cafes & takeout", one: "Cafe", color: FOOD, symbol: "cup.and.saucer.fill", also: "coffee bakery juice eat breakfast", note: "Coffee, bakeries and takeout counters.", from: ["native_region_cafes_takeout", "native_region_juice_bars"] },
  { id: "stall", group: "food", name: "Food stalls & trucks", one: "Food stall", color: FOOD, symbol: "fork.knife", also: "street food kiosk truck eat", note: "Street food, kiosks and trucks.", from: ["native_region_food_kiosks", "native_region_street_food"] },
  { id: "bar", group: "food", name: "Bars & clubs", one: "Bar", color: FOOD, symbol: "wineglass.fill", also: "pub nightclub drink club", note: "Bars, pubs and nightclubs.", from: ["native_region_bars", "native_region_clubs"] },
  { id: "train", group: "around", name: "Trains & ferries", one: "Station", color: AROUND, symbol: "tram.fill", also: "station metro metromover ferry boat subway", note: "Stations and ferry terminals.", from: ["train_stations", "ferry_terminals"] },
]
