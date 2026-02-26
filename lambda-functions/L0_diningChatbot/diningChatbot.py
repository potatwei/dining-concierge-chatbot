import json
import boto3

lex = boto3.client("lexv2-runtime")

def lambda_handler(event, context):
    body = json.loads(event['body'])
    user_msg = body.get('messages')[0].get('unstructured').get('text')
    print('User:', user_msg)

    session_id = "temp-1234"
    
    try:
        response = lex.recognize_text(
            botId='${lex_bot_id}',
            botAliasId='${lex_bot_alias_id}',
            localeId='en_US',
            sessionId=session_id,
            text=user_msg,
        )
    except Exception as e:
        print(f"Error getting response from Lex: {e}")
        return {
            'statusCode': 400,
            'body': json.dumps({'error': f"Error getting response from Lex: {e}"})
        }

    lex_msgs = response.get('messages')
    if lex_msgs is None:
        print("Error invalid Lex response")
        print("Response:", response)
        return {
            'statusCode': 400,
            'body': json.dumps({'error': f"Error invalid Lex response: {response}"})
        }

    messages = {'messages': []}
    for msg in lex_msgs:
        messages['messages'].append(
            {
                'type': 'unstructured',
                'unstructured': {'text': msg['content']}
            }
        )


    print("Messages:", messages)
    
    return {
        'statusCode': 200,
        'headers': {
            'Access-Control-Allow-Origin': '*',
            'Access-Control-Allow-Headers': 'Content-Type,X-Amz-Date,Authorization,X-Api-Key',
            'Access-Control-Allow-Methods': 'POST,OPTIONS'
        },
        'body': json.dumps(messages)
    }