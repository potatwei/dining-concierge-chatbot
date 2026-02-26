import json
# import datetime
import boto3
# import uuid
import os
import requests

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
        
    message = response.get('Messages')[0]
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
    data = message_body.get('Date')
    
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
        
    print(response.data)
        
    return {
            'statusCode': 200,
            'body': 'Success'
        }