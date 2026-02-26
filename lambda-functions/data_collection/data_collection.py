import json
import boto3
import os
import time
from botocore.exceptions import ClientError
import requests
from datetime import datetime
from decimal import Decimal

DYNAMODB_TABLE = os.environ.get("DYNAMODB_TABLE")
SECRET_NAME = os.environ.get("SECRET_NAME")
AWS_REGION_VAL = os.environ.get("AWS_REGION_VAL")
OPENSEARCH_ENDPOINT = os.environ.get("OPENSEARCH_ENDPOINT")
OPENSEARCH_USERNAME = os.environ.get('OPENSEARCH_USERNAME')
OPENSEARCH_PASSWORD = os.environ.get("OPENSEARCH_PASSWORD")
PER_SEARCH_LIMIT = 40
YELP_MAX_RESULTS = 240

# Use this code snippet in your app.
# If you need more information about configurations
# or implementing the sample code, visit the AWS docs:
# https://aws.amazon.com/developer/language/python/
def get_secret():
    # Create a Secrets Manager client
    session = boto3.session.Session()
    client = session.client(
        service_name='secretsmanager',
        region_name=AWS_REGION_VAL
    )

    try:
        get_secret_value_response = client.get_secret_value(
            SecretId=SECRET_NAME
        )
    except ClientError as e:
        # For a list of exceptions thrown, see
        # https://docs.aws.amazon.com/secretsmanager/latest/apireference/API_GetSecretValue.html
        raise e
    secret = get_secret_value_response['SecretString']

    return secret


def get_restaurants(api_key, location, search_term, offset, limit=50):
    headers = {"Authorization": f"Bearer {api_key}"}

    url = "https://api.yelp.com/v3/businesses/search"
    params = {
        "location": location,
        "term": search_term,
        "limit": limit,
        "offset": offset, 
    }
    print("API Request:", url, params)

    try:
        response = requests.get(url, headers=headers, params=params, timeout=10)
        response.raise_for_status()
    except requests.exceptions.HTTPError as e:
        print(f"HTTP error {e.response.status_code}: {e}")
        return [], 0
    except Exception as e:
        print("Error getting all_restaurants with api", e)
        return [], 0

    data = response.json()
    print("Data from api:", data)

    businesses = data.get('businesses')
    total = data.get('total', 0)

    return businesses, total


def float_to_decimal(obj):
    if isinstance(obj, float):
        return Decimal(str(obj))
    elif isinstance(obj, dict):
        return {k: float_to_decimal(v) for k, v in obj.items()}
    elif isinstance(obj, list):
        return [float_to_decimal(i) for i in obj]
    return obj


def write_db(valid_restaurants, table):
    try:
        with table.batch_writer() as batch:
            for restaurant in valid_restaurants:
                restaurant = float_to_decimal(restaurant)
                batch.put_item(Item=restaurant)
        print("Successfully write to DB")
    except ClientError as e:
        print("Error:", e.response['Error']['Message'])


def write_opensearch(all_restaurants, cuisine):
    for i, restaurant in enumerate(all_restaurants):
        if i % 5 != 0: # only add 1 every 5 all_restaurants
            continue
    
        restaurant_id = restaurant.get('id')
        if not restaurant_id:
            print("can't find restaurant id in write_opensearch")
            continue
        
        doc = {
            "RestaurantID": restaurant_id,
            "Cuisine": cuisine,
        }
        
        url = f'{OPENSEARCH_ENDPOINT}/restaurants/_doc/{restaurant_id}'
        headers = {"Content-Type": "application/json"}
        
        try:
            response = requests.put(
                url,
                auth=(OPENSEARCH_USERNAME, OPENSEARCH_PASSWORD),
                headers=headers,
                json=doc,
                timeout=10,
            )
            if response.status_code not in [200, 201]:
                print(f"Error inserting {restaurant_id}: {response.text}")
            else:
                print(f"Inserted {restaurant_id} with cuisine {cuisine}")
        except Exception as e:
            print(f"Error putting data in opensearch: {e}")


def add_with_deduplicate(restaurants_to_add, 
                         existing_restaurant_ids: set, 
                         existing_restaurants: list,):
    count = 0
    for res in restaurants_to_add:
        if res['id'] not in existing_restaurant_ids:
            existing_restaurant_ids.add(res['id'])
            res['insertedAtTimestamp'] = datetime.now().isoformat()
            existing_restaurants.append(res)
            count += 1
    print(f"Fetched count: {len(restaurants_to_add)}, Duplicated count: {len(restaurants_to_add)-count}")
    return count


def lambda_handler(event, context):
    db = boto3.resource('dynamodb', region_name=AWS_REGION_VAL)
    table = db.Table(DYNAMODB_TABLE)
    api_key = get_secret()

    manhattan_neighborhoods = [
        "Downtown Manhattan", "Midtown Manhattan", "Uptown Manhattan"
    ]

    cuisines = ['chinese', 'italian', 'korean', 'japanese', 'indian']
    all_restaurants = list()
    restaurant_ids = set()
    for cuisine in cuisines:
        count = 0
        offset = 0
        location_idx = 0
        restaurants_of_cuisine = list()
        total = float("inf")
        search_term = f"{cuisine} food"
        while count <= 200:
            if offset + PER_SEARCH_LIMIT > min(total, YELP_MAX_RESULTS):
                location_idx += 1
                offset = 0
                if location_idx >= len(manhattan_neighborhoods):
                    print("Run out of search locations")
                    break
                print("Reach the end of restaurant. Search next location", manhattan_neighborhoods[location_idx])


            fetched_restaurants, total = get_restaurants(api_key, 
                                                         manhattan_neighborhoods[location_idx],
                                                         search_term, 
                                                         offset, 
                                                         PER_SEARCH_LIMIT)
            if not fetched_restaurants:
                print("No restaurant fetched, continue with next cuisine")
                break


            valid_count = add_with_deduplicate(restaurants_to_add=fetched_restaurants,
                                               existing_restaurant_ids=restaurant_ids,
                                               existing_restaurants=restaurants_of_cuisine)
            count += valid_count
            offset += PER_SEARCH_LIMIT
            print(search_term, "- Count:", count, "Total:", total)
            if offset >= 1000:
                print('Offset reaches 1000')
                break

            time.sleep(0.2)
            
        write_opensearch(restaurants_of_cuisine, cuisine)
        all_restaurants.extend(restaurants_of_cuisine)

    print(f"Data collection finished, restaurant count: {len(all_restaurants)}")
    print("Top 3 all_restaurants:", all_restaurants[:3])

    write_db(all_restaurants, table)

    message = {}    
    return {
        'statusCode': 200,
        'body': json.dumps(message)
    }
