import json
# import datetime
import boto3
# import uuid
import os
import requests
import random

# Configuration
sqs = boto3.client('sqs')
db = boto3.resource('dynamodb', region_name='us-east-1')
table = db.Table('YelpData')
ses = boto3.client('ses')
SQS_URL = os.getenv('SQS_URL')
OPENSEARCH_ENDPOINT = os.getenv('OPENSEARCH_ENDPOINT')
OPENSEARCH_USERNAME = os.getenv('OPENSEARCH_USERNAME')
OPENSEARCH_PASSWORD = os.getenv('OPENSEARCH_PASSWORD')

def lambda_handler(event, context):
    print("Event:", event)

    try:
        response = sqs.receive_message(
            QueueUrl=SQS_URL,
            WaitTimeSeconds=5
        )
        print(f'Message received. Response: {response}')
    except Exception as e:
        print(f"Error receiving from SQS: {e}")
        return {
            'statusCode': 400,
            'body': f"Error receiving from SQS: {e}"
        }
        
    messages = response.get('Messages')
    if not messages:
        return {'statusCode': 200, 'body': 'No messages'}
    message = messages[0]
    if not message:
        return {
            'statusCode': 400,
            'body': f"Error getting message from SQS response. Response: {response}"
        }
    message_body = json.loads(message.get('Body'))
    if not message_body:
        return {
            'statusCode': 400,
            'body': f"Error getting body from message. Message: {message}"
        }
    
    print(message_body)
    cuisine = message_body.get('Cuisine')
    email = message_body.get('Email')
    headcount = message_body.get('HeadCount')
    time = message_body.get('Time')
    location = message_body.get('Location')
    date = message_body.get('Date')
    
    url = f'{OPENSEARCH_ENDPOINT}/restaurants/_search/'
    query = {'query': {'match': {'Cuisine': cuisine}}}
    
    try:
        response = requests.get(
            url,
            auth=(OPENSEARCH_USERNAME, OPENSEARCH_PASSWORD),
            json=query,
            timeout=10,
        )
        if response.status_code not in [200, 201]:
            print(f"Error searching {response.text}")
    except Exception as e:
        print(f"Error putting data in opensearch: {e}")
        
    print(json.dumps(response.json()))
    restaurants = response.json()['hits']['hits']
    if not restaurants:
        print("Error no restaurants queried from opensearch")
        return {'statusCode': 400, 'body': 'Failed'}

    restaurant_ids = [restaurant['_source']['RestaurantID'] for restaurant in restaurants]
    selected_restaurant_ids = random.sample(restaurant_ids, 3)
    
    email_subject = f"Restaurant Suggestions for {cuisine} cuisine"
    email_body = f"Here is my recommendation for {cuisine} restaurants in {location} for {headcount} people on {date} at {time}: \n\n"

    for restaurant_id in selected_restaurant_ids:
        response = table.get_item(Key={'id': restaurant_id})
        restaurant = response.get('Item')
        if not restaurant:
            print(f"No restaurant found for id: {restaurant_id}")
            return {'statusCode': 400, 'body': 'Failed'}
        
        email_restaurant = (f'Name: {restaurant['name']}\n'
                            f'Location: {', '.join(restaurant['location']['display_address'])}\n'
                            )
        email_body += email_restaurant
        

    try:
        repsonse = ses.send_email(
            Source = 'shihang.wei@nyu.edu',
            Destination = {
                'ToAddresses': [email]
            },
            Message = {
                'Subject': {
                    'Data': email_subject,
                    'Charset': 'UTF-8'
                },
                'Body': {
                    'Text': {
                        'Data': email_body,
                        'Charset': 'UTF-8'
                    }
                }
            }
        )
    except Exception as e:
        print(f"Error sending email with SES: {restaurant_id}")
        return {'statusCode': 400, 'body': 'Failed'}
    
    sqs.delete_message(
        QueueUrl=SQS_URL,
        ReceiptHandle=message['ReceiptHandle']
    )
    print('SQS Message Deleted')
    
    return {
            'statusCode': 200,
            'body': 'Success'
        }