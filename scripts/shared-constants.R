# Shared crop and palay series constants for extraction and plotting scripts.

CROP_ITEMS <- c(
  "Total", "Palay", "Corn", "Banana", "Coconut", "Mango", "Sugarcane",
  "Pineapple", "Cassava", "Rubber", "Sweet Potato", "Onion", "Eggplant",
  "Coffee", "Tobacco", "Abaca", "Tomato", "Potato", "Ampalaya", "Cabbage",
  "Calamansi", "Mongo", "Cacao", "Other Crops"
)

TOP_CROPS <- c("Sugarcane", "Palay", "Coconut", "Banana", "Corn")
OTHER_CROPS_ITEM <- "Other Crops"
OTHER_CROPS_LABEL <- "Other crops"
MERGED_CROPS <- setdiff(CROP_ITEMS, c("Total", TOP_CROPS, OTHER_CROPS_ITEM))
MERGED_ITEM <- sprintf("Other named crops (%d)", length(MERGED_CROPS))
PALAY_SERIES <- c("Total", "Irrigated", "Rainfed", "January-June", "July-December")
