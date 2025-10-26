import os

FOODS = [
# Fruits
    "apple fruit", "banana", "orange", "grape", "watermelon", "strawberry", "blueberry", "lemon", "lime", "peach", "pear", "pineapple", "mango", "cherry", "avocado", "plum", "apricot", "kiwi", "cantaloupe", "honeydew", "pomegranate", "fig", "raspberry", "blackberry fruit",
    # Vegetables
    "tomato", "potato", "onion", "carrot", "cucumber", "lettuce", "spinach", "broccoli", "cauliflower", "bell pepper", "corn", "peas", "cabbage", "zucchini", "eggplant", "sweet potato", "asparagus", "artichoke", "beet", "radish", "turnip", "celery", "mushroom", "garlic", "ginger",
    # Grains & Breads
    "rice", "bread", "pasta", "noodles", "oatmeal", "cereal", "tortilla", "bagel", "pita", "bun", "biscuit", "roll", "scone", "english muffin", "cornbread",
    # Proteins
    "chicken", "beef", "pork", "fish", "shrimp", "egg", "turkey", "lamb", "sausage", "bacon", "ham", "meatball", "salmon", "tuna", "crab", "lobster", "duck", "veal",
    # Dairy
    "milk", "cheese", "yogurt", "butter", "cream", "ice cream", "cottage cheese", "sour cream", "whipped cream",
    # Popular Dishes
    "pizza", "hamburger", "sandwich", "hot dog", "soup", "salad", "fries", "chips", "taco", "burrito", "wrap", "stew", "curry", "lasagna", "spaghetti", "fried rice", "sushi", "pancake", "waffle", "omelette", "toast", "dumpling", "spring roll", "roast chicken", "grilled cheese", "mashed potatoes", "scrambled eggs", "meatloaf", "chili", "shepherd's pie", "quiche", "fajitas", "sloppy joe", "pot roast", "chicken nuggets", "fish sticks", "mac and cheese", "chicken parmesan", "beef stew", "egg salad", "tuna salad", "coleslaw", "potato salad", "deviled eggs", "stuffed peppers", "cabbage rolls", "beef stroganoff", "chicken alfredo", "shrimp scampi", "chicken fried rice", "beef tacos", "chicken quesadilla", "vegetable stir fry",
    # Sweets & Snacks
    "cookie", "cake", "brownie", "donut", "muffin", "croissant", "pie", "pudding", "custard", "jelly", "jam", "honey", "chocolate", "candy", "granola bar", "ice pop", "marshmallow", "rice pudding", "apple pie", "banana bread", "lemon bar", "cheesecake", "carrot cake", "cinnamon roll", "shortbread", "macaron", "eclair", "tiramisu", "trifle", "sherbet", "fudge"
]

DATASET_DIR = "dataset"
missing_foods = []

for food in FOODS:
    folder = os.path.join(DATASET_DIR, food.replace(" ", "_").lower())
    if not os.path.exists(folder) or not any(os.scandir(folder)):
        missing_foods.append(food)

print("Foods missing images or empty folders:")
for food in missing_foods:
    print(food)