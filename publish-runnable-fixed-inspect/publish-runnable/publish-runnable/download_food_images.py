from google_images_download import google_images_download

# List of foods to download (edit/add as needed)
FOODS = [
    # Fruits
    "apple", "banana", "orange", "grape", "watermelon", "strawberry", "blueberry", "lemon", "lime", "peach", "pear", "pineapple", "mango", "cherry", "avocado", "plum", "apricot", "kiwi", "cantaloupe", "honeydew", "pomegranate", "fig", "raspberry", "blackberry",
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

LIMIT = 100  # Number of images per food
OUTPUT_DIR = "dataset"

def download_images(food_list, limit=LIMIT, output_dir=OUTPUT_DIR):
    response = google_images_download.googleimagesdownload()
    for food in food_list:
        arguments = {
            "keywords": food,
            "limit": limit,
            "print_urls": True,
            "format": "jpg",
            "output_directory": output_dir,
            "image_directory": food.replace(" ", "_")
        }
        try:
            response.download(arguments)
        except Exception as e:
            print(f"Error downloading {food}: {e}")

if __name__ == "__main__":
    download_images(FOODS)
